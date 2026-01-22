# frozen_string_literal: true

# == Schema Information
#
# Table name: sk_templates
#
#  id               :bigint           not null, primary key
#  name             :string           not null
#  template_type    :integer          not null, default(0)  # 0=dpp_template, 1=dpw_template
#  province_code    :string                                 # Province code for DPW templates
#  template_content :text                                   # HTML template content
#  is_active        :boolean          default(true)
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#

class SkTemplate < ApplicationRecord
  # Template types
  enum :template_type, {
    dpp_template: 0,   # Template from DPP for DPW and DPD
    dpw_template: 1    # Template from each DPW for DPC
  }, prefix: true

  # Attachments
  has_one_attached :template_file # Word/PDF template file

  # Associations
  belongs_to :province, class_name: 'Region', foreign_key: 'province_code', primary_key: 'code', optional: true

  # Validations
  validates :name, presence: true
  validates :template_type, presence: true
  validates :province_code, presence: true, if: :template_type_dpw_template?
  validates :province_code, uniqueness: { scope: :template_type }, allow_nil: true

  # Scopes
  scope :active, -> { where(is_active: true) }
  scope :dpp, -> { where(template_type: :dpp_template) }
  scope :dpw, -> { where(template_type: :dpw_template) }
  scope :for_province, ->(code) { where(province_code: code) }

  # Class method to find the appropriate template for a party unit
  def self.for_unit(party_unit)
    case party_unit.unit_type.to_sym
    when :dpw, :dpd
      # DPW and DPD use DPP template
      active.dpp.first
    when :dpc
      # DPC uses template from their parent DPW's province
      province_code = find_province_code(party_unit)
      active.dpw.for_province(province_code).first || active.dpp.first
    else
      active.dpp.first
    end
  end

  # Helper to find province code from unit hierarchy
  def self.find_province_code(party_unit)
    # Find the DPW ancestor
    dpw = party_unit.ancestors.find { |u| u.unit_type == 'dpw' }
    dpw&.region_code
  end

  # Generate SK content by replacing placeholders
  def generate_content(party_unit:, members:, sk_number: nil)
    content = template_content.presence || default_template

    # Replace placeholders
    replacements = {
      '{{UNIT_NAME}}' => party_unit.name,
      '{{UNIT_TYPE}}' => party_unit.unit_type.upcase,
      '{{REGION_NAME}}' => party_unit.region&.name || '-',
      '{{SK_NUMBER}}' => sk_number || generate_sk_number(party_unit),
      '{{SK_DATE}}' => I18n.l(Date.current, format: :long),
      '{{CURRENT_YEAR}}' => Date.current.year.to_s,
      '{{MEMBERS_TABLE}}' => generate_members_table(members),
      '{{KETUA_NAME}}' => find_member_name(members, 'Ketua'),
      '{{SEKRETARIS_NAME}}' => find_member_name(members, 'Sekretaris'),
      '{{BENDAHARA_NAME}}' => find_member_name(members, 'Bendahara')
    }

    replacements.each do |placeholder, value|
      content = content.gsub(placeholder, value.to_s)
    end

    content
  end

  private

  def default_template
    <<~HTML
      <div class="sk-document">
        <div class="sk-header">
          <h1>SURAT KEPUTUSAN</h1>
          <h2>DEWAN PIMPINAN PUSAT</h2>
          <h3>PARTAI GERAKAN RAKYAT</h3>
          <p>Nomor: {{SK_NUMBER}}</p>
        </div>
      #{'  '}
        <div class="sk-title">
          <p>TENTANG</p>
          <p><strong>PENGUKUHAN PENGURUS {{UNIT_TYPE}} {{REGION_NAME}}</strong></p>
        </div>
      #{'  '}
        <div class="sk-content">
          <p>Dewan Pimpinan Pusat Partai Gerakan Rakyat, dengan ini menetapkan:</p>
      #{'    '}
          <h4>MEMUTUSKAN</h4>
      #{'    '}
          <p>Menetapkan susunan pengurus {{UNIT_NAME}} sebagai berikut:</p>
      #{'    '}
          {{MEMBERS_TABLE}}
      #{'    '}
          <p>Surat Keputusan ini berlaku sejak tanggal ditetapkan.</p>
        </div>
      #{'  '}
        <div class="sk-footer">
          <p>Ditetapkan di: Jakarta</p>
          <p>Pada tanggal: {{SK_DATE}}</p>
      #{'    '}
          <div class="sk-signatures">
            <div class="signature-block">
              <p>KETUA UMUM</p>
              <div class="signature-space"></div>
              <p>_____________________</p>
            </div>
            <div class="signature-block">
              <p>SEKRETARIS JENDERAL</p>
              <div class="signature-space"></div>
              <p>_____________________</p>
            </div>
          </div>
        </div>
      </div>
    HTML
  end

  def generate_sk_number(party_unit)
    year = Date.current.year
    sequence = SkRequest.where(party_unit: party_unit).count + 1
    "SK/#{party_unit.unit_type.upcase}/#{party_unit.region_code}/#{sequence.to_s.rjust(4, '0')}/#{year}"
  end

  def generate_members_table(members)
    return '<p>-</p>' if members.blank?

    rows = members.map.with_index do |member, idx|
      "<tr><td>#{idx + 1}</td><td>#{member.position}</td><td>#{member.full_name}</td></tr>"
    end.join("\n")

    <<~HTML
      <table class="members-table">
        <thead>
          <tr>
            <th>No</th>
            <th>Jabatan</th>
            <th>Nama</th>
          </tr>
        </thead>
        <tbody>
          #{rows}
        </tbody>
      </table>
    HTML
  end

  def find_member_name(members, position)
    members.find { |m| m.position == position }&.full_name || '-'
  end
end
