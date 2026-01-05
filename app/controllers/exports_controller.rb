# frozen_string_literal: true

class ExportsController < ApplicationController
  before_action :set_export, only: %i[show download destroy]

  # GET /exports
  def index
    @exports = current_user.party_unit.exports
                           .includes(:requested_by)
                           .order(created_at: :desc)
                           .page(params[:page])
  end

  # GET /exports/:id
  def show
  end

  # GET /exports/:id/download
  def download
    unless @export.ready_for_download?
      redirect_to exports_path, alert: 'Export belum siap atau sudah expired.'
      return
    end

    redirect_to rails_blob_path(@export.file, disposition: 'attachment')
  end

  # DELETE /exports/:id
  def destroy
    if @export.destroy
      redirect_to exports_path, notice: 'Export berhasil dihapus.'
    else
      redirect_to exports_path, alert: 'Gagal menghapus export.'
    end
  end

  private

  def set_export
    @export = current_user.party_unit.exports.find(params[:id])
  end
end
