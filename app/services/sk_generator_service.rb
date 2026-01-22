class SkGeneratorService
  include ActionView::Helpers::NumberHelper

  def initialize(target_unit, sk_number: nil, sk_date: nil)
    @target_unit = target_unit
    @issuer_unit = determine_issuer
    @template = find_template
    @sk_number_override = sk_number
    @sk_date_override = sk_date
  end

  def generate_pdf
    Prawn::Document.new(page_size: 'A4', margin: [50, 60]) do |pdf|
      # 1. KOP SURAT (Header)
      draw_header(pdf)

      # 2. NOMOR SURAT
      draw_sk_number(pdf)

      # 3. JUDUL SK
      draw_title(pdf)

      # 4. MEMUTUSKAN (Content)
      draw_content(pdf)

      # 5. LAMPIRAN (Anggota)
      pdf.start_new_page
      draw_attachment_header(pdf)
      draw_member_table(pdf)

      # 6. SIGNATURE
      draw_signature(pdf)
    end
  end

  # Generate HTML content using template
  def generate_html
    return default_html_content unless @template

    @template.generate_content(
      party_unit: @target_unit,
      members: @target_unit.members,
      sk_number: sk_number
    )
  end

  # Get the template being used
  attr_reader :template

  private

  def find_template
    SkTemplate.for_unit(@target_unit)
  end

  def determine_issuer
    # Rules:
    # DPW & DPD -> SK emitted by DPP
    # DPC -> SK emitted by Parent DPW
    if @target_unit.unit_type_dpw? || @target_unit.unit_type_dpd?
      PartyUnit.find_by(unit_type: :dpp)
    elsif @target_unit.unit_type_dpc?
      # Find the DPW parent (DPC -> DPD -> DPW)
      # Accessing ancestors to find DPW
      @target_unit.ancestors.find_by(unit_type: :dpw)
    else
      # Fallback for DPP itself (self-issued?) or error
      PartyUnit.find_by(unit_type: :dpp)
    end
  end

  def sk_number
    return @sk_number_override if @sk_number_override.present?

    # Format: SK-[ISSUER_CODE]/[SEQ]/[YEAR]
    # This is a placeholder logic.
    year = Time.current.year
    seq = @target_unit.id.to_s.rjust(3, '0') # Simple sequence based on ID

    issuer_code = @issuer_unit.unit_type.upcase
    issuer_region = @issuer_unit.region_code || 'PUSAT'

    "SK-#{issuer_code}-#{issuer_region}/#{seq}/#{year}"
  end

  def draw_header(pdf)
    # Header Styling
    pdf.bounding_box([0, pdf.cursor], width: pdf.bounds.width) do
      # Logo placeholder (or use attached logo if available)
      # if @issuer_unit.logo.attached?
      #    pdf.image StringIO.new(@issuer_unit.logo.download), width: 60, at: [0, pdf.cursor]
      # end

      pdf.text 'PARTAI GERAKAN RAKYAT', align: :center, size: 16, style: :bold
      pdf.text @issuer_unit.name.upcase, align: :center, size: 14, style: :bold

      address_text = @issuer_unit.address.presence || 'Alamat Sekretariat: Belum diatur'
      pdf.text address_text, align: :center, size: 10
    end

    pdf.move_down 5
    pdf.stroke_horizontal_line 0, pdf.bounds.width
    pdf.move_down 20
  end

  def draw_sk_number(pdf)
    pdf.text 'SURAT KEPUTUSAN', align: :center, size: 12, style: :bold
    pdf.text "Nomor: #{sk_number}", align: :center, size: 11
    pdf.move_down 20
  end

  def draw_title(pdf)
    pdf.text 'TENTANG', align: :center, size: 11, style: :bold
    pdf.text "PENGESAHAN SUSUNAN PENGURUS #{@target_unit.name.upcase}", align: :center, size: 11, style: :bold
    pdf.move_down 20
  end

  def draw_content(pdf)
    pdf.text 'Menimbang:', style: :bold
    pdf.indent(20) do
      pdf.text 'dst...'
    end
    pdf.move_down 10

    pdf.text 'Mengingat:', style: :bold
    pdf.indent(20) do
      pdf.text 'dst...'
    end
    pdf.move_down 10

    pdf.text 'MEMUTUSKAN', align: :center, style: :bold
    pdf.move_down 10

    pdf.text 'Menetapkan:', style: :bold
    pdf.indent(20) do
      pdf.text "1. Mengesahkan susunan pengurus #{@target_unit.name} sebagaimana terlampir."
      pdf.text '2. Surat Keputusan ini berlaku sejak tanggal ditetapkan.'
    end
    pdf.move_down 30
  end

  def draw_attachment_header(pdf)
    pdf.text 'LAMPIRAN', align: :center, style: :bold
    pdf.text "SUSUNAN PENGURUS #{@target_unit.name.upcase}", align: :center, style: :bold
    pdf.move_down 20
  end

  def draw_member_table(pdf)
    data = [['No', 'Nama Lengkap', 'Jabatan', 'NIK']]
    @target_unit.members.order(:position).each_with_index do |m, i|
      # Mask NIK: show first 6 and last 4 digits
      nik_display = if m.nik_encrypted.present?
                      nik = m.nik_encrypted.to_s
                      nik.length > 10 ? "#{nik[0..5]}****#{nik[-4..]}" : "******#{nik[-4..]}"
                    else
                      '****************'
                    end

      data << [
        (i + 1).to_s,
        m.full_name,
        m.position || 'Anggota',
        nik_display
      ]
    end

    pdf.table(data, header: true, width: pdf.bounds.width,
                    column_widths: { 0 => 30, 1 => 170, 2 => 140, 3 => 135.28 }) do
      row(0).style(font_style: :bold, background_color: 'eeeeee')
    end
    pdf.move_down 30
  end

  def draw_signature(pdf)
    date_str = if @sk_date_override.present?
                 I18n.l(@sk_date_override, format: :long)
               else
                 I18n.l(Date.today, format: :long)
               end

    pdf.text "Ditetapkan di: #{@issuer_unit.region&.name || 'Jakarta'}"
    pdf.text "Pada Tanggal: #{date_str}"
    pdf.move_down 20

    # Signature Block
    pdf.text @issuer_unit.name.upcase, align: :right, style: :bold
    pdf.move_down 10

    # Signature & Stamp Logic
    start_y = pdf.cursor

    # Signature
    if @issuer_unit.signature_image.attached?
      # Embed Signature
      pdf.bounding_box([pdf.bounds.width - 150, start_y], width: 150, height: 60) do
        pdf.image StringIO.new(@issuer_unit.signature_image.download), height: 50, position: :center
      rescue StandardError
        nil
      end
    else
      pdf.move_down 50 # Space for manual signature
    end

    # Stamp Overlay (shifted slightly left of signature)
    if @issuer_unit.stamp_image.attached?
      pdf.bounding_box([pdf.bounds.width - 180, start_y], width: 100, height: 80) do
        pdf.transparent(0.8) do
          pdf.image StringIO.new(@issuer_unit.stamp_image.download), height: 70
        rescue StandardError
          nil
        end
      end
    end

    pdf.move_cursor_to start_y - 60

    # Names
    kp_name = @issuer_unit.kp_name.presence || '(Nama Ketua)'

    pdf.text kp_name.upcase, align: :right, style: :bold, mode: :fill
    pdf.text 'KETUA', align: :right, style: :bold
  end

  def default_html_content
    <<~HTML
      <div class="sk-document">
        <h1>SURAT KEPUTUSAN</h1>
        <h2>TENTANG PENGESAHAN PENGURUS #{@target_unit.name.upcase}</h2>
        <p>Nomor: #{sk_number}</p>
        <p>Ditetapkan pada: #{I18n.l(Date.current, format: :long)}</p>
      </div>
    HTML
  end
end
