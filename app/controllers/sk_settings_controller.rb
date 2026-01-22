# frozen_string_literal: true

# Controller for SK Template and Numbering Settings
# DPP manages templates for DPW/DPD, each DPW manages their template for DPC
class SkSettingsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_party_unit
  before_action :ensure_can_manage_sk_settings!

  # GET /sk_settings
  # Show settings for current user's unit
  def index
    @current_template = find_current_template
    @sk_numbering = {
      prefix: @party_unit.sk_prefix || default_prefix,
      last_number: @party_unit.sk_last_number || 0
    }

    # Load SK history for this issuer
    @recent_sks = SkRequest.joins(:party_unit)
                           .where(sk_requests_for_issuer)
                           .where.not(sk_number: nil)
                           .order(created_at: :desc)
                           .limit(10)
  end

  # POST /sk_settings
  # Upload/update template
  def create
    template = find_or_initialize_template

    template.template_file.attach(params[:template_file]) if params[:template_file].present?

    template.template_content = params[:template_content] if params[:template_content].present?

    template.name = params[:template_name] || "SK Template #{@party_unit.name}"
    template.is_active = true

    if template.save
      redirect_to sk_settings_path, notice: 'Template berhasil disimpan.'
    else
      redirect_to sk_settings_path, alert: "Gagal menyimpan template: #{template.errors.full_messages.join(', ')}"
    end
  end

  # PATCH /sk_settings/:id
  # Update SK numbering settings
  def update
    if params[:sk_prefix].present? || params[:reset_numbering].present?
      updates = {}
      updates[:sk_prefix] = params[:sk_prefix] if params[:sk_prefix].present?
      updates[:sk_last_number] = 0 if params[:reset_numbering] == '1'

      if @party_unit.update(updates)
        redirect_to sk_settings_path, notice: 'Pengaturan nomor SK berhasil disimpan.'
      else
        redirect_to sk_settings_path, alert: 'Gagal menyimpan pengaturan.'
      end
    else
      redirect_to sk_settings_path, alert: 'Tidak ada perubahan.'
    end
  end

  private

  def set_party_unit
    @party_unit = current_user.party_unit
    redirect_to dashboard_path, alert: 'Anda harus terdaftar di unit partai.' unless @party_unit
  end

  def ensure_can_manage_sk_settings!
    # Only DPP and DPW can manage SK settings
    return if @party_unit.unit_type_dpp? || @party_unit.unit_type_dpw?

    redirect_to dashboard_path, alert: 'Hanya DPP dan DPW yang dapat mengatur template SK.'
  end

  def find_current_template
    if @party_unit.unit_type_dpp?
      SkTemplate.active.dpp.first
    else
      # DPW - find their province template
      SkTemplate.active.dpw.for_province(@party_unit.region_code).first
    end
  end

  def find_or_initialize_template
    if @party_unit.unit_type_dpp?
      SkTemplate.find_or_initialize_by(template_type: :dpp_template)
    else
      SkTemplate.find_or_initialize_by(
        template_type: :dpw_template,
        province_code: @party_unit.region_code
      )
    end
  end

  def default_prefix
    year = Time.current.year
    if @party_unit.unit_type_dpp?
      "SK/DPP/#{year}/"
    else
      "SK/DPW-#{@party_unit.region_code}/#{year}/"
    end
  end

  def sk_requests_for_issuer
    if @party_unit.unit_type_dpp?
      { party_units: { unit_type: %i[dpw dpd] } }
    else
      ['party_units.ancestry LIKE ? AND party_units.unit_type = ?',
       "#{@party_unit.id}/%", PartyUnit.unit_types[:dpc]]
    end
  end
end
