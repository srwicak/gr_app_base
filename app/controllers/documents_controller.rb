# frozen_string_literal: true

class DocumentsController < ApplicationController
  before_action :set_party_unit
  before_action :set_document, only: %i[show edit update destroy approve reject download]

  # GET /party_units/:party_unit_id/documents
  def index
    @documents = @party_unit.documents.order(created_at: :desc)
  end

  # GET /party_units/:party_unit_id/documents/:id
  def show
  end

  # GET /party_units/:party_unit_id/documents/new
  def new
    @document = @party_unit.documents.build

    # Pre-select document type if provided
    return unless params[:document_type].present?

    @document.document_type = params[:document_type]
  end

  # GET /party_units/:party_unit_id/documents/:id/edit
  def edit
  end

  # POST /party_units/:party_unit_id/documents
  def create
    @document = @party_unit.documents.build(document_params)
    @document.uploaded_by = current_user

    # Auto-assign category based on document_type
    @document.category = Document.category_for_type(@document.document_type) if @document.document_type.present?

    if @document.save
      redirect_to party_unit_documents_path(@party_unit),
                  notice: 'Dokumen berhasil diupload.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  # PATCH/PUT /party_units/:party_unit_id/documents/:id
  def update
    if @document.update(document_params)
      redirect_to party_unit_document_path(@party_unit, @document),
                  notice: 'Dokumen berhasil diperbarui.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # DELETE /party_units/:party_unit_id/documents/:id
  def destroy
    @document.destroy
    redirect_to party_unit_documents_path(@party_unit),
                notice: 'Dokumen berhasil dihapus.'
  end

  # POST /party_units/:party_unit_id/documents/:id/approve
  def approve
    @document.approve!
    redirect_to party_unit_documents_path(@party_unit),
                notice: 'Dokumen disetujui.'
  end

  # POST /party_units/:party_unit_id/documents/:id/reject
  def reject
    @document.reject!
    redirect_to party_unit_documents_path(@party_unit),
                notice: 'Dokumen ditolak.'
  end

  # GET /party_units/:party_unit_id/documents/:id/download
  def download
    if @document.file.attached?
      redirect_to rails_blob_path(@document.file, disposition: 'attachment')
    else
      redirect_to party_unit_documents_path(@party_unit),
                  alert: 'File tidak ditemukan.'
    end
  end

  # GET /party_units/:party_unit_id/documents/bulk_download
  def bulk_download
    # Create a zip file with all documents
    zip_file = DocumentZipService.create_zip(@party_unit.documents)

    send_data zip_file,
              filename: "dokumen_#{@party_unit.name.parameterize}_#{Date.current.strftime('%Y%m%d')}.zip",
              type: 'application/zip',
              disposition: 'attachment'
  end

  private

  def set_party_unit
    @party_unit = PartyUnit.find(params[:party_unit_id])
  end

  def set_document
    @document = @party_unit.documents.find(params[:id])
  end

  def document_params
    params.require(:document).permit(:name, :category, :document_type, :file, :valid_until)
  end
end
