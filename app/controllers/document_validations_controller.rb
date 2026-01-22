# frozen_string_literal: true

# Controller for hierarchical document validation
# Parent units can validate documents of their child units
class DocumentValidationsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_party_unit
  before_action :ensure_can_validate
  before_action :set_child_unit, only: %i[show validate validate_all invalidate bulk_validate]
  before_action :set_document, only: %i[validate invalidate]

  # GET /document_validations
  # List direct children with document validation status
  # Hierarchical drill-down: DPP sees DPW, select DPW to see DPD, select DPD to see DPC
  def index
    # Determine the parent unit to show children for
    # If parent_id param is provided, drill down into that unit
    if params[:parent_id].present?
      @viewing_unit = @party_unit.descendants.find_by(id: params[:parent_id])
      unless @viewing_unit
        redirect_to document_validations_path, alert: 'Unit tidak ditemukan.'
        return
      end
    else
      @viewing_unit = @party_unit
    end

    # Only load direct children - much faster!
    @child_units = @viewing_unit.children.includes(:region, :statistic, documents: :uploaded_by).order('regions.name')

    @child_units_with_stats = @child_units.map do |child|
      docs = child.documents
      required_count = Document.required_types_for(child).count
      stat = child.statistic

      # Use cached stats for descendant info (avoid N+1)
      has_children = !child.unit_type_dpc?
      descendant_count = stat&.total_children || 0

      {
        unit: child,
        total_documents: docs.count,
        required_documents: required_count,
        validated_count: docs.where(is_manually_validated: true).count,
        all_validated: required_count > 0 && docs.where(is_manually_validated: true).count >= required_count,
        completion_percentage: required_count > 0 ? (docs.count.to_f / required_count * 100).round(1) : 0,
        has_children: has_children,
        descendant_count: descendant_count
      }
    end

    # Calculate summary stats for current view
    @summary_stats = {
      total: @child_units_with_stats.count,
      validated: @child_units_with_stats.count { |u| u[:all_validated] },
      pending: @child_units_with_stats.count { |u| !u[:all_validated] && u[:total_documents] > 0 },
      empty: @child_units_with_stats.count { |u| u[:total_documents].zero? }
    }

    # Breadcrumb for drill-down navigation
    @breadcrumb = build_validation_breadcrumb(@viewing_unit)
  end

  # GET /document_validations/:id
  # Show documents of a specific child unit for validation
  def show
    @documents = @child_unit.documents.includes(:uploaded_by, :validated_by).order(:document_type)
    @required_types = Document.required_types_for(@child_unit)

    # Group documents by type for easier display
    @documents_by_type = @documents.group_by(&:document_type)

    # Calculate validation stats
    @validation_stats = {
      total: @documents.count,
      validated: @documents.where(is_manually_validated: true).count,
      pending: @documents.where(is_manually_validated: false).count,
      required: @required_types.count
    }

    @default_message = build_default_validation_message
  end

  # POST /document_validations/:id/validate
  # Validate a single document
  def validate
    @document.validate_manually!(current_user, params[:notes])

    redirect_to document_validation_path(@child_unit), notice: "Dokumen '#{@document.name}' berhasil divalidasi."
  end

  # POST /document_validations/:id/validate_all
  # Bulk validate all documents of a child unit
  def validate_all
    validated_count = 0

    @child_unit.documents.where(is_manually_validated: false).find_each do |doc|
      doc.validate_manually!(current_user)
      validated_count += 1
    end

    redirect_to document_validation_path(@child_unit), notice: "#{validated_count} dokumen berhasil divalidasi."
  end

  # POST /document_validations/:id/bulk_validate
  # Validate selected documents of a child unit
  def bulk_validate
    document_ids = params[:document_ids] || []
    validated_count = 0

    if document_ids.any?
      @child_unit.documents.where(id: document_ids, is_manually_validated: false).find_each do |doc|
        doc.validate_manually!(current_user)
        validated_count += 1
      end
    end

    redirect_to document_validation_path(@child_unit),
                notice: "#{validated_count} dokumen terpilih berhasil divalidasi."
  end

  # DELETE /document_validations/:id/invalidate
  # Remove validation from a document
  def invalidate
    @document.invalidate_validation!

    redirect_to document_validation_path(@child_unit), notice: "Validasi dokumen '#{@document.name}' dibatalkan."
  end

  private

  def set_party_unit
    @party_unit = current_user.party_unit
    redirect_to dashboard_path, alert: 'Anda harus terdaftar di unit partai.' unless @party_unit
  end

  def ensure_can_validate
    # Only parent units (DPP, DPW, DPD) can validate child documents
    return unless @party_unit.unit_type_dpc?

    redirect_to dashboard_path, alert: 'Unit DPC tidak memiliki akses validasi dokumen.'
  end

  def set_child_unit
    # Allow access to any descendant, not just direct children
    @child_unit = @party_unit.descendants.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to document_validations_path, alert: 'Unit tidak ditemukan atau bukan bawahan Anda.'
  end

  def set_document
    @document = @child_unit.documents.find(params[:document_id])
  rescue ActiveRecord::RecordNotFound
    redirect_to document_validation_path(@child_unit), alert: 'Dokumen tidak ditemukan.'
  end

  # Build breadcrumb for hierarchical navigation
  def build_validation_breadcrumb(current_unit)
    crumbs = []

    # Add ancestors between party_unit and current_unit
    if current_unit != @party_unit
      # Find path from party_unit to current_unit
      current_unit.ancestors.each do |ancestor|
        next unless @party_unit.descendants.include?(ancestor) || ancestor == @party_unit

        crumbs << {
          name: ancestor.name,
          url: ancestor == @party_unit ? document_validations_path : document_validations_path(parent_id: ancestor.id),
          current: false
        }
      end

      # Add current unit
      crumbs << {
        name: current_unit.name,
        url: nil,
        current: true
      }
    end

    crumbs
  end

  def build_default_validation_message
    # 1. Dokumen yang belum diupload (Wajib tapi belum ada file)
    missing_required = @required_types.select { |type| @documents_by_type[type.to_s].blank? }

    # 2. Dokumen yang sudah diupload tapi belum valid (atau salah)
    invalid_docs = @documents.reject(&:manually_validated?)

    msg = "Halo #{@child_unit.representative_name},\n\nBerikut adalah update mengenai validasi dokumen untuk unit #{@child_unit.name}:\n\n"

    has_issue = false

    if missing_required.any?
      has_issue = true
      msg += "*DOKUMEN BELUM DIUPLOAD:*\n"
      missing_required.each do |type|
        msg += "• #{type.to_s.humanize}\n"
      end
      msg += "\n"
    end

    if invalid_docs.any?
      has_issue = true
      msg += "*DOKUMEN PERLU PERBAIKAN / BELUM VALID:*\n"
      invalid_docs.each do |doc|
        msg += "• #{doc.name} (#{doc.document_type.to_s.humanize})\n"
      end
      msg += "\n"
    end

    msg += if has_issue
             'Mohon segera lengkapi atau perbaiki dokumen di atas. '
           else
             'Semua dokumen telah dinyatakan valid. Terima kasih! '
           end

    msg += "Silakan login ke sistem untuk melakukan pengecekan.\n\nTerima kasih."
    msg
  end
end
