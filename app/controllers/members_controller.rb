class MembersController < ApplicationController
  before_action :authenticate_user!
  before_action :set_party_unit
  before_action :set_member, only: %i[edit update destroy]

  def index
    # List members for the current party unit
    @members = @party_unit.members.order(created_at: :desc)
  end

  def new
    @member = @party_unit.members.build
  end

  def create
    members_params = params[:members] || []
    saved_count = 0
    errors = []

    members_params.each do |_idx, member_data|
      # Handle New vs Update
      if member_data[:id].present?
        # UPDATE Existing Member
        begin
          member = @party_unit.members.find(member_data[:id])

          # Only update fields that are present or meaningful
          attrs_to_update = {
            full_name: member_data[:full_name],
            position: member_data[:position]
          }

          # Only update NIK/Phone/BirthDate if NIK is provided (implies re-entry/change)
          if member_data[:nik_encrypted].present?
            # Parse gender/dob from NEW NIK
            nik = member_data[:nik_encrypted]
            day_raw = nik[6..7].to_i
            gender = day_raw > 40 ? :female : :male

            day = day_raw > 40 ? day_raw - 40 : day_raw
            month = nik[8..9].to_i
            year_short = nik[10..11].to_i
            year = year_short > (Date.today.year % 100) ? 1900 + year_short : 2000 + year_short
            birth_date = begin
              Date.new(year, month, day)
            rescue StandardError
              Date.today - 20.years
            end

            attrs_to_update.merge!(
              nik_encrypted: member_data[:nik_encrypted],
              gender: gender,
              birth_date: birth_date
            )
          end

          # Update phone if provided
          attrs_to_update[:phone_encrypted] = member_data[:phone_encrypted] if member_data[:phone_encrypted].present?

          member.assign_attributes(attrs_to_update)

          if member.save
            saved_count += 1
          else
            errors << "#{member_data[:position]}: #{member.errors.full_messages.join(', ')}"
          end
        rescue ActiveRecord::RecordNotFound
          # Ignore invalid IDs
        end
      else
        # CREATE New Member
        next if member_data[:full_name].blank? || member_data[:nik_encrypted].blank?

        # Parse gender from NIK
        nik = member_data[:nik_encrypted]
        day_raw = nik[6..7].to_i
        gender = day_raw > 40 ? :female : :male

        # Extract birth date from NIK
        day = day_raw > 40 ? day_raw - 40 : day_raw
        month = nik[8..9].to_i
        year_short = nik[10..11].to_i
        year = year_short > (Date.today.year % 100) ? 1900 + year_short : 2000 + year_short
        birth_date = begin
          Date.new(year, month, day)
        rescue StandardError
          Date.today - 20.years
        end

        member = @party_unit.members.build(
          full_name: member_data[:full_name],
          nik_encrypted: member_data[:nik_encrypted],
          phone_encrypted: member_data[:phone_encrypted],
          position: member_data[:position],
          gender: gender,
          birth_date: birth_date,
          registered_by: current_user
        )

        if member.save
          saved_count += 1
        else
          errors << "#{member_data[:position]}: #{member.errors.full_messages.join(', ')}"
        end
      end
    end

    if errors.any?
      redirect_to new_party_unit_member_path(@party_unit),
                  alert: "Tersimpan #{saved_count}. Gagal: #{errors.join('; ')}"
    else
      redirect_to dashboard_unit_path(@party_unit), notice: "#{saved_count} anggota kepengurusan berhasil disimpan."
    end
  end

  def edit
    # @member is set by before_action
  end

  def update
    # @member is set by before_action

    attrs_to_update = {
      full_name: member_params[:full_name],
      phone_encrypted: member_params[:phone_encrypted]
    }

    # Only update NIK/Gender/BirthDate if NIK is provided
    if member_params[:nik_encrypted].present?
      nik = member_params[:nik_encrypted]
      day_raw = nik[6..7].to_i
      gender = day_raw > 40 ? :female : :male

      day = day_raw > 40 ? day_raw - 40 : day_raw
      month = nik[8..9].to_i
      year_short = nik[10..11].to_i
      year = year_short > (Date.today.year % 100) ? 1900 + year_short : 2000 + year_short
      birth_date = begin
        Date.new(year, month, day)
      rescue StandardError
        Date.today - 20.years
      end

      attrs_to_update.merge!(
        nik_encrypted: nik,
        gender: gender,
        birth_date: birth_date
      )
    end

    if @member.update(attrs_to_update)
      redirect_to dashboard_unit_path(@party_unit), notice: 'Data pengurus berhasil diperbarui.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @member.destroy
    redirect_to dashboard_unit_path(@party_unit), notice: 'Anggota berhasil dihapus.'
  end

  private

  def set_party_unit
    # Ensure we use the unit from params if provided (for admin/drill-down),
    # otherwise fallback to current user's unit.
    # Note: For now, assuming management is done on current_user's unit or passed unit.
    if params[:party_unit_id].present?
      @party_unit = PartyUnit.find(params[:party_unit_id])
      authorize_management!(@party_unit)
    else
      @party_unit = current_user.party_unit
    end
  end

  def set_member
    @member = @party_unit.members.find(params[:id])
  end

  def member_params
    params.require(:member).permit(:full_name, :nik_encrypted, :position, :birth_date, :phone_encrypted)
  end

  def authorize_management!(unit)
    # Use the new hierarchical authorization method
    return if current_user.can_create_member_for?(unit)

    redirect_to dashboard_path, alert: 'Anda tidak memiliki akses untuk mengelola unit ini.'
  end
end
