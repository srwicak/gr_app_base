# frozen_string_literal: true

class PartyUnitsController < ApplicationController
  before_action :set_party_unit, only: %i[show edit update destroy sk_pdf export_documents generate_sk
                                          request_sk download_blank_sk upload_signed_sk save_sk_details]

  # GET /party_units
  def index
    @party_units = PartyUnit.includes(:region, :parent, :statistic)
                            .order(:unit_type, :name)
                            .page(params[:page])
                            .per(20)
  end

  # GET /party_units/:id
  def show
    @children = @party_unit.children.includes(:region, :statistic)
                           .page(params[:page])
                           .per(20)
    @members = @party_unit.members.page(params[:member_page]).per(10)
    @documents = @party_unit.documents
    @statistic = @party_unit.statistic
  end

  # GET /party_units/new
  def new
    @party_unit = PartyUnit.new
  end

  # POST /party_units
  def create
    @party_unit = PartyUnit.new(party_unit_params)

    if @party_unit.save
      redirect_to @party_unit, notice: 'Unit partai berhasil dibuat.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  # GET /party_units/:id/edit
  def edit
  end

  # PATCH/PUT /party_units/:id
  def update
    if @party_unit.update(party_unit_params)
      redirect_to @party_unit, notice: 'Unit partai berhasil diperbarui.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /party_units/:id
  def destroy
    @party_unit.destroy
    redirect_to party_units_url, notice: 'Unit partai berhasil dihapus.'
  end

  # GET /party_units/:id/sk
  def sk_pdf
    pdf = PdfGeneratorService.generate_sk(@party_unit)

    send_data pdf.render,
              filename: "SK_#{@party_unit.name.parameterize}_#{Date.current.strftime('%Y%m%d')}.pdf",
              type: 'application/pdf',
              disposition: 'inline' # Show in browser
  end

  # POST /party_units/:id/export_documents
  def export_documents
    export = @party_unit.exports.create!(
      requested_by: current_user,
      export_type: 'documents'
    )

    BulkDownloadJob.perform_later(export.id)

    respond_to do |format|
      format.html do
        redirect_to exports_path, notice: 'Export dimulai. Refresh halaman untuk melihat progress.'
      end
      format.turbo_stream
    end
  end

  # POST /party_units/:id/generate_sk
  # For demo: removed ready_for_verification check
  def generate_sk
    # Generate PDF (demo mode - no verification check)
    pdf = SkGeneratorService.new(@party_unit).generate_pdf

    # Increment SK generated counter
    @party_unit.statistic.increment!(:total_sk_generated) if @party_unit.statistic

    send_data pdf.render,
              filename: "sk_#{@party_unit.name.parameterize}_#{Date.today}.pdf",
              type: 'application/pdf',
              disposition: 'inline' # Show in browser for demo
  end

  # POST /party_units/:id/request_sk
  # Unit requests SK to be signed by DPP
  def request_sk
    unless current_user.can_request_sk?(@party_unit)
      redirect_to dashboard_unit_path(@party_unit), alert: 'Anda tidak dapat request SK untuk unit ini.'
      return
    end

    # Check if unit is ready for SK
    unless @party_unit.members_count_met? && @party_unit.women_quota_met?
      redirect_to dashboard_unit_path(@party_unit),
                  alert: 'Unit belum memenuhi syarat. Lengkapi data kepengurusan terlebih dahulu.'
      return
    end

    # Create SK request
    sk_request = @party_unit.sk_requests.create!(
      requested_by: current_user,
      status: :pending
    )

    # Update party unit SK status
    @party_unit.update!(sk_status: :sk_requested)

    # Send notification to DPP
    SkNotificationService.notify_sk_requested(@party_unit, sk_request)

    redirect_to dashboard_path,
                notice: 'Permintaan SK berhasil dikirim. DPP akan segera memproses.'
  end

  # GET /party_units/:id/download_blank_sk
  # Authority (DPP/DPW) downloads blank SK (unsigned) with Manual Number & Date
  # POST /party_units/:id/save_sk_details
  # Step 1: Generate SK Number & Date
  def save_sk_details
    unless current_user.can_manage_sk_requests?
      redirect_to dashboard_path, alert: 'Akses ditolak.'
      return
    end

    sk_request = @party_unit.sk_requests.order(created_at: :desc).first
    unless sk_request
      redirect_to dashboard_path, alert: 'Tidak ada permintaan SK.'
      return
    end

    sk_number = params[:sk_number]
    sk_date = params[:sk_date].present? ? Date.parse(params[:sk_date]) : Date.current

    if sk_request.update(sk_number: sk_number, sk_date: sk_date)
      sk_request.mark_as_downloaded!
      @party_unit.update!(sk_status: :sk_blank_generated)
      redirect_back(fallback_location: dashboard_path, notice: 'Nomor SK berhasil digenerate.')
    else
      redirect_back(fallback_location: dashboard_path,
                    alert: "Gagal generate SK: #{sk_request.errors.full_messages.join(', ')}")
    end
  end

  # GET /party_units/:id/download_blank_sk
  # Step 2: Download PDF using saved details
  def download_blank_sk
    unless current_user.can_manage_sk_requests?
      redirect_to dashboard_path, alert: 'Akses ditolak.'
      return
    end

    sk_request = @party_unit.sk_requests.order(created_at: :desc).first
    unless sk_request && sk_request.sk_number.present?
      redirect_to dashboard_path, alert: 'SK belum digenerate.'
      return
    end

    pdf = SkGeneratorService.new(
      @party_unit,
      sk_number: sk_request.sk_number,
      sk_date: sk_request.sk_date
    ).generate_pdf

    send_data pdf.render,
              filename: "SK_BLANK_#{@party_unit.name.parameterize}_#{sk_request.sk_date}.pdf",
              type: 'application/pdf',
              disposition: 'attachment'
  end

  # POST /party_units/:id/upload_signed_sk
  # DPP uploads signed SK
  def upload_signed_sk
    unless current_user.can_manage_sk_requests?
      redirect_to dashboard_path, alert: 'Akses ditolak.'
      return
    end

    sk_request = @party_unit.sk_requests.order(created_at: :desc).first

    unless sk_request&.can_upload_signed_sk?
      redirect_to dashboard_path, alert: 'SK request tidak ditemukan atau sudah diproses.'
      return
    end

    # Attach signed SK file
    if params[:signed_sk].present?
      sk_request.signed_sk.attach(params[:signed_sk])
      @party_unit.signed_sk.attach(params[:signed_sk])

      sk_request.mark_as_uploaded!
      @party_unit.update!(sk_status: :sk_uploaded)

      redirect_to dashboard_path, notice: 'SK yang sudah ditandatangani berhasil diupload.'
    else
      redirect_to dashboard_path, alert: 'File SK harus dilampirkan.'
    end
  end

  private

  def set_party_unit
    @party_unit = PartyUnit.find(params[:id])
  end

  def party_unit_params
    params.require(:party_unit).permit(
      :name, :unit_type, :region_id, :region_code, :parent_id, :status,
      :target_member_count, :logo, :address, :kp_name, :sekjen_name,
      :signature_image, :stamp_image
    )
  end
end
