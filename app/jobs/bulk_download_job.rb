# frozen_string_literal: true

require 'zip'
require 'tempfile'

# Background job for bulk document download with memory-efficient streaming
# Streams files to disk instead of loading into RAM to prevent OOM kills
#
# Usage:
#   BulkDownloadJob.perform_later(export_id)

class BulkDownloadJob < ApplicationJob
  queue_as :default

  # Retry strategy
  retry_on ActiveRecord::RecordNotFound, wait: 5.seconds, attempts: 3
  retry_on StandardError, wait: :exponentially_longer, attempts: 5

  def perform(export_id)
    @export = Export.find(export_id)
    @export.mark_as_processing!

    # Create temporary file for ZIP
    temp_file = Tempfile.new(['bulk_download', '.zip'])

    begin
      # Build ZIP with streaming
      file_count, total_size = build_zip_archive(temp_file.path)

      # Attach ZIP to export record
      attach_zip_to_export(temp_file, file_count, total_size)

      Rails.logger.info("Bulk download completed: #{file_count} files, #{total_size} bytes")
    rescue StandardError => e
      @export.mark_as_failed!(e.message)
      Rails.logger.error("Bulk download failed: #{e.message}")
      raise
    ensure
      temp_file.close
      temp_file.unlink # Delete temp file
    end
  end

  private

  def build_zip_archive(zip_path)
    file_count = 0
    total_size = 0

    Zip::OutputStream.open(zip_path) do |zip|
      # Process party unit and all descendants
      process_party_unit(@export.party_unit, zip) do |size|
        file_count += 1
        total_size += size
      end
    end

    [file_count, total_size]
  end

  def process_party_unit(unit, zip, &block)
    # Create folder for this unit
    folder_name = sanitize_filename("#{unit.region_code}_#{unit.name}")

    # Process documents in batches to avoid memory issues
    unit.documents.with_attached_file.find_each(batch_size: 50) do |document|
      next unless document.file.attached?

      begin
        add_file_to_zip(zip, document, folder_name)
        yield document.file.byte_size if block_given?
      rescue StandardError => e
        Rails.logger.warn("Failed to add file #{document.id}: #{e.message}")
      end
    end

    # Recursively process children
    unit.children.find_each(batch_size: 20) do |child|
      process_party_unit(child, zip, &block)
    end
  end

  def add_file_to_zip(zip, document, folder_name)
    # Build file path: FolderName/Category/Filename.ext
    category = document.category.presence || 'Uncategorized'
    file_path = "#{folder_name}/#{sanitize_filename(category)}/#{document.file.filename}"

    # Download file to memory stream (ActiveStorage handles this efficiently)
    zip.put_next_entry(file_path)

    # Stream file content in chunks to avoid loading entire file into RAM
    document.file.download do |chunk|
      zip.write(chunk)
    end
  end

  def attach_zip_to_export(temp_file, file_count, total_size)
    # Attach ZIP file to export
    @export.file.attach(
      io: File.open(temp_file.path),
      filename: "export_#{@export.party_unit.region_code}_#{Time.current.strftime('%Y%m%d_%H%M%S')}.zip",
      content_type: 'application/zip'
    )

    # Mark as completed
    @export.mark_as_completed!(count: file_count, size: total_size)
  end

  def sanitize_filename(filename)
    # Remove invalid characters for file paths
    filename.gsub(/[^0-9A-Za-z.\-_]/, '_').squeeze('_').truncate(100)
  end
end
