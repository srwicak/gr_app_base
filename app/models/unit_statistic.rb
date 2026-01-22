# frozen_string_literal: true

# == Schema Information
#
# Table name: unit_statistics
#
#  id                   :bigint           not null, primary key
#  party_unit_id        :bigint           not null
#  total_members        :integer          default(0), not null
#  total_women          :integer          default(0), not null
#  total_documents      :integer          default(0), not null
#  completed_documents  :integer          default(0), not null
#  readiness_percentage :decimal(5, 2)    default(0.0), not null
#  calculated_at        :datetime
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#

class UnitStatistic < ApplicationRecord
  # Associations
  belongs_to :party_unit

  # Validations
  validates :party_unit_id, presence: true, uniqueness: true
  validates :total_members, numericality: { greater_than_or_equal_to: 0 }
  validates :total_women, numericality: { greater_than_or_equal_to: 0 }
  validates :total_documents, numericality: { greater_than_or_equal_to: 0 }
  validates :completed_documents, numericality: { greater_than_or_equal_to: 0 }
  validates :readiness_percentage, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }

  # Scopes
  scope :ready, -> { where('readiness_percentage >= ?', 80) }
  scope :in_progress, -> { where('readiness_percentage >= ? AND readiness_percentage < ?', 50, 80) }
  scope :not_ready, -> { where('readiness_percentage < ?', 50) }

  # Instance methods
  def recalculate!
    ActiveRecord::Base.transaction do
      docs = party_unit.documents
      update!(
        total_members: party_unit.members.count,
        total_women: party_unit.members.gender_female.count,
        total_documents: docs.count,
        completed_documents: docs.approved.count,
        validated_documents: docs.where(is_manually_validated: true).count,
        calculated_at: Time.current
      )

      calculate_readiness!
    end
  end

  def calculate_readiness!
    score = 0
    max_score = 100

    # 1. Member count requirement (30 points)
    member_requirement = party_unit.minimum_member_requirement
    if total_members >= member_requirement
      score += 30
    elsif total_members > 0
      score += (total_members.to_f / member_requirement * 30).round(2)
    end

    # 2. Women quota requirement (20 points)
    women_requirement = party_unit.minimum_women_requirement
    if total_women >= women_requirement
      score += 20
    elsif total_women > 0
      score += (total_women.to_f / women_requirement * 20).round(2)
    end

    # 3. Document completeness (50 points)
    required_documents = required_document_count
    if required_documents > 0
      score += if completed_documents >= required_documents
                 50
               else
                 (completed_documents.to_f / required_documents * 50).round(2)
               end
    elsif total_documents >= 3
      score += 50 # Minimal 3 dokumen jika tidak ada requirement spesifik
    end

    percentage = [(score.to_f / max_score * 100).round(2), 100].min
    update_column(:readiness_percentage, percentage)
  end

  def recalculate_hierarchy!
    ActiveRecord::Base.transaction do
      # 1. Update own stats (members/docs)
      recalculate!

      # 2. Update hierarchy stats from children
      children_stats = party_unit.children.includes(:statistic)

      # For leaf nodes (DPC), total_children is 0
      if children_stats.empty?
        update!(
          total_children: 0,
          complete_children: 0,
          is_successful: check_success_criteria
        )
      else
        # For parent nodes (DPP, DPW, DPD)
        update!(
          total_children: children_stats.count,
          complete_children: children_stats.select { |c| c.statistic&.is_successful? }.count,
          is_successful: check_success_criteria
        )
      end
    end
  end

  def check_success_criteria
    case party_unit.unit_type.to_sym
    when :dpc
      # DPC: Lengkap jika members & docs terpenuhi
      readiness_percentage >= 100
    when :dpd
      # DPD: Sukses jika 50% DPC-nya sukses
      return false if total_children.zero?

      (complete_children.to_f / total_children * 100) >= 50
    when :dpw
      # DPW: Sukses jika 75% DPD-nya sukses
      return false if total_children.zero?

      (complete_children.to_f / total_children * 100) >= 75
    when :dpp
      # DPP: Sukses jika 100% DPW-nya sukses
      return false if total_children.zero?

      (complete_children.to_f / total_children * 100) >= 100
    else
      false
    end
  end

  def status_color
    percentage = if party_unit.unit_type_dpc?
                   readiness_percentage
                 else
                   total_children > 0 ? (complete_children.to_f / total_children * 100) : 0
                 end

    if is_successful?
      'orange'
    elsif percentage <= 0
      'red'
    elsif percentage <= 50
      'yellow'
    else
      'green'
    end
  end

  def status_label
    if is_successful?
      'Aman'
    elsif readiness_percentage > 0
      'Proses'
    else
      'Belum Lengkap'
    end
  end

  private

  def required_document_count
    Document.required_types_for(party_unit).count
  end
end
