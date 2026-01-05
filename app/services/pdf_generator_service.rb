# frozen_string_literal: true

require 'prawn'
require 'prawn/table'

# Service to generate official SK (Surat Keputusan) PDF documents
#
# Usage:
#   pdf = PdfGeneratorService.new(party_unit).generate_sk
#   send_data pdf.render, filename: "SK_#{party_unit.name}.pdf", type: 'application/pdf'

class PdfGeneratorService
  attr_reader :party_unit, :pdf

  def initialize(party_unit)
    @party_unit = party_unit
    @pdf = Prawn::Document.new(
      page_size: 'A4',
      page_layout: :portrait,
      margin: [50, 50, 50, 50]
    )
  end

  # Class method for convenience
  def self.generate_sk(party_unit)
    new(party_unit).generate_sk
  end

  def generate_sk
    build_header
    build_sk_number
    build_body
    build_member_table
    build_footer

    pdf
  end

  private

  def build_header
    # Logo placeholder (can be replaced with actual logo)
    pdf.move_down 10
    pdf.text 'PARTAI POLITIK', align: :center, size: 16, style: :bold
    pdf.text "#{party_unit.name.upcase}", align: :center, size: 14, style: :bold

    pdf.text party_unit.region.name.upcase, align: :center, size: 12 if party_unit.region

    pdf.move_down 20
    pdf.stroke_horizontal_rule
    pdf.move_down 20
  end

  def build_sk_number
    sk_number = "SK/#{party_unit.region_code}/#{party_unit.unit_type.upcase}/#{Time.current.strftime('%Y/%m/%d')}"

    pdf.text 'SURAT KEPUTUSAN', align: :center, size: 14, style: :bold
    pdf.text "Nomor: #{sk_number}", align: :center, size: 11
    pdf.move_down 15

    pdf.text 'TENTANG', align: :center, size: 12, style: :bold
    pdf.text "PENETAPAN PENGURUS #{party_unit.name.upcase}", align: :center, size: 12, style: :bold
    pdf.move_down 20
  end

  def build_body
    # MENIMBANG section
    pdf.text 'MENIMBANG:', style: :bold, size: 11
    pdf.move_down 5

    considerations = [
      'Bahwa dalam rangka pelaksanaan kegiatan organisasi diperlukan pengurus yang sah;',
      "Bahwa berdasarkan hasil Musyawarah telah terpilih pengurus #{party_unit.name};",
      'Bahwa perlu menetapkan susunan pengurus dengan Surat Keputusan.'
    ]

    considerations.each_with_index do |text, index|
      pdf.text "#{('a'.ord + index).chr}. #{text}", indent_paragraphs: 20, size: 10
      pdf.move_down 5
    end

    pdf.move_down 10

    # MEMUTUSKAN section
    pdf.text 'MEMUTUSKAN:', style: :bold, size: 11
    pdf.move_down 5

    pdf.text 'Menetapkan:', style: :bold, size: 10
    pdf.text 'KESATU', indent_paragraphs: 20, style: :bold, size: 10
    pdf.text "Mengesahkan susunan pengurus #{party_unit.name} sebagaimana tercantum dalam lampiran keputusan ini.",
             indent_paragraphs: 40, size: 10
    pdf.move_down 5

    pdf.text 'KEDUA', indent_paragraphs: 20, style: :bold, size: 10
    pdf.text 'Keputusan ini berlaku sejak tanggal ditetapkan.',
             indent_paragraphs: 40, size: 10

    pdf.move_down 20
  end

  def build_member_table
    pdf.text 'LAMPIRAN', style: :bold, size: 11
    pdf.text "SUSUNAN PENGURUS #{party_unit.name.upcase}", style: :bold, size: 11
    pdf.move_down 10

    # Get members grouped by position
    members = party_unit.members.order(:position, :full_name)

    if members.empty?
      pdf.text 'Belum ada pengurus yang terdaftar.', size: 10, style: :italic
      return
    end

    # Prepare table data
    table_data = [
      ['No', 'Nama Lengkap', 'Jabatan', 'Tempat/Tgl Lahir']
    ]

    members.each_with_index do |member, index|
      birth_info = member.birth_date ? member.birth_date.strftime('%d/%m/%Y') : '-'

      table_data << [
        (index + 1).to_s,
        member.full_name,
        member.position || 'Anggota',
        birth_info
      ]
    end

    # Draw table
    pdf.table(table_data,
              header: true,
              width: pdf.bounds.width,
              cell_style: {
                size: 9,
                padding: [5, 8],
                borders: %i[top bottom left right],
                border_color: '333333'
              },
              row_colors: %w[F0F0F0 FFFFFF]) do
      row(0).font_style = :bold
      row(0).background_color = 'CCCCCC'
      row(0).align = :center

      columns(0).align = :center
      columns(0).width = 30
    end

    pdf.move_down 20
  end

  def build_footer
    location = party_unit.region&.name || 'Jakarta'
    date = Time.current.strftime('%d %B %Y')

    pdf.move_down 10
    pdf.text "Ditetapkan di: #{location}", align: :right, size: 10
    pdf.text "Tanggal: #{date}", align: :right, size: 10
    pdf.move_down 30

    # Signature placeholder
    pdf.text "Ketua #{party_unit.name}", align: :right, size: 10, style: :bold
    pdf.move_down 50
    pdf.text '(____________________)', align: :right, size: 10
    pdf.text 'Nama Ketua', align: :right, size: 9
  end
end
