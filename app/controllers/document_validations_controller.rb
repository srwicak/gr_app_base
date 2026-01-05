# frozen_string_literal: true

# Controller for hierarchical document validation
# Parent units can validate documents of their child units
class DocumentValidationsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_party_unit
  before_action :ensure_can_validate
  before_action :set_child_unit, only: %i[show validate validate_all invalidate]
  before_action :set_document, only: %i[validate invalidate]

  # GET /document_validations
  # List all child units with their document validation status
  def index
    @child_units = @party_unit.children.includes(:region, :statistic, :documents).order('regions.name')

    @child_units_with_stats = @child_units.map do |child|
      docs = child.documents
      required_count = Document.required_types_for(child).count

      {
        unit: child,
        total_documents: docs.count,
        required_documents: required_count,
        validated_count: docs.where(is_manually_validated: true).count,
        all_validated: docs.count > 0 && docs.where(is_manually_validated: false).count.zero?,
        completion_percentage: required_count > 0 ? (docs.count.to_f / required_count * 100).round(1) : 0
      }
    end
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
  end

  # POST /document_validations/:id/validate
  # Validate a single document
  def validate
    @document.validate_manually!(current_user, params[:notes])

    respond_to do |format|
      format.html do
        redirect_to document_validation_path(@child_unit), notice: "Dokumen '#{@document.name}' berhasil divalidasi."
      end
      format.turbo_stream
    end
  end

  # POST /document_validations/:id/validate_all
  # Bulk validate all documents of a child unit
  def validate_all
    validated_count = 0

    @child_unit.documents.where(is_manually_validated: false).find_each do |doc|
      doc.validate_manually!(current_user)
      validated_count += 1
    end

    respond_to do |format|
      format.html do
        redirect_to document_validation_path(@child_unit), notice: "#{validated_count} dokumen berhasil divalidasi."
      end
      format.turbo_stream
    end
  end

  # DELETE /document_validations/:id/invalidate
  # Remove validation from a document
  def invalidate
    @document.invalidate_validation!

    respond_to do |format|
      format.html do
        redirect_to document_validation_path(@child_unit), notice: "Validasi dokumen '#{@document.name}' dibatalkan."
      end
      format.turbo_stream
    end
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
    @child_unit = @party_unit.children.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to document_validations_path, alert: 'Unit tidak ditemukan atau bukan bawahan langsung Anda.'
  end

  def set_document
    @document = @child_unit.documents.find(params[:document_id])
  rescue ActiveRecord::RecordNotFound
    redirect_to document_validation_path(@child_unit), alert: 'Dokumen tidak ditemukan.'
  end
end
