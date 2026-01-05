# frozen_string_literal: true

# Service untuk menghitung statistik hierarki party units
# Kriteria sukses:
# - DPC: Lengkap jika memiliki minimal anggota dan 3 dokumen lengkap
# - DPD: Sukses jika 50% dari DPC-nya lengkap
# - DPW: Sukses jika 75% dari DPD-nya sukses
# - DPP: Sukses jika 100% dari DPW-nya sukses
class HierarchyStatisticsService
  attr_reader :unit

  def initialize(unit)
    @unit = unit
  end

  # Hitung statistik untuk unit ini
  def calculate_statistics
    {
      unit_id: unit.id,
      unit_name: unit.name,
      unit_type: unit.unit_type,
      total_children: total_children_count,
      complete_children: complete_children_count,
      completion_percentage: completion_percentage,
      is_successful: successful?,
      success_threshold: success_threshold_percentage,
      member_stats: member_statistics,
      document_stats: document_statistics,
      children_details: children_details
    }
  end

  # Persentase threshold untuk sukses
  def success_threshold_percentage
    case unit.unit_type.to_sym
    when :dpc then 100.0 # Harus lengkap
    when :dpd then 50.0  # 50% DPC harus lengkap
    when :dpw then 75.0  # 75% DPD harus sukses
    when :dpp then 100.0 # 100% DPW harus sukses
    else 0.0
    end
  end

  # Count total children (from cache)
  def total_children_count
    unit.statistic&.total_children || 0
  end

  # Count complete/successful children (from cache)
  def complete_children_count
    unit.statistic&.complete_children || 0
  end

  # Persentase kelengkapan children
  def completion_percentage
    return unit.statistic.readiness_percentage if unit.unit_type_dpc? # Use readiness for leaf nodes

    total = total_children_count
    return 0.0 if total.zero?

    (complete_children_count.to_f / total * 100).round(2)
  end

  # Apakah unit ini sukses (from cache)
  def successful?
    unit.statistic&.is_successful || false
  end

  # Statistik anggota (from cache)
  def member_statistics
    stat = unit.statistic
    {
      total: stat&.total_members || 0,
      male: (stat&.total_members || 0) - (stat&.total_women || 0), # Estimate if not stored
      female: stat&.total_women || 0,
      required_minimum: unit.minimum_member_requirement,
      required_women: unit.minimum_women_requirement,
      quota_met: (stat&.total_women || 0) >= unit.minimum_women_requirement,
      count_met: (stat&.total_members || 0) >= unit.minimum_member_requirement
    }
  end

  # Statistik dokumen (from cache)
  def document_statistics
    stat = unit.statistic
    required_docs = required_document_count
    approved = stat&.completed_documents || 0

    {
      total: stat&.total_documents || 0,
      approved: approved,
      pending: (stat&.total_documents || 0) - approved, # Estimate
      rejected: 0, # Not stored in cache yet
      required: required_docs,
      complete: approved >= required_docs
    }
  end

  # Detail children dengan statistik masing-masing
  def children_details
    # Use includes to avoid N+1
    unit.children.includes(:statistic).map do |child|
      stat = child.statistic
      {
        id: child.id,
        name: child.name,
        type: child.unit_type,
        region_code: child.region_code,
        is_successful: stat&.is_successful || false,
        completion_percentage: calculate_child_completion(child, stat),
        total_children: stat&.total_children || 0,
        complete_children: stat&.complete_children || 0,
        member_count: stat&.total_members || 0,
        document_count: stat&.completed_documents || 0
      }
    end
  end

  private

  def calculate_child_completion(child, stat)
    return 0.0 unless stat
    return stat.readiness_percentage if child.unit_type_dpc?
    return 0.0 if stat.total_children.zero?

    (stat.complete_children.to_f / stat.total_children * 100).round(2)
  end

  def required_document_count
    # Jumlah dokumen wajib berdasarkan tingkatan unit
    case unit.unit_type.to_sym
    when :dpp then 5
    when :dpw then 4
    when :dpd then 4
    when :dpc then 3
    else 3
    end
  end
end
