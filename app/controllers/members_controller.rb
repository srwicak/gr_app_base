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

  def check_nik
    nik = params[:nik]
    if nik.blank? || nik.length != 16
      render json: { valid: true }
      return
    end

    # Deterministic search
    duplicate = Member.find_by(nik_encrypted: nik)
    if duplicate
      render json: {
        valid: false,
        message: "NIK sudah terdaftar di #{duplicate.party_unit&.name || 'Unit lain'}",
        unit: duplicate.party_unit&.name
      }
    else
      render json: { valid: true }
    end
  end

  def create
    members_params = params[:members] || []
    saved_count = 0
    errors = []

    members_params.each do |_idx, member_data|
      # Skip if essential fields are blank (for new rows)
      next if member_data[:id].blank? && (member_data[:full_name].blank? || member_data[:nik_encrypted].blank?)

      if member_data[:id].present?
        # UPDATE Existing Member
        begin
          member = @party_unit.members.find(member_data[:id])

          # Only update if fields changed to avoid unnecessary re-parsing
          attrs = {
            full_name: member_data[:full_name],
            position: member_data[:position],
            phone_encrypted: member_data[:phone_encrypted]
          }

          # Update NIK and other fields if provided (and not dummy NIK)
          if member_data[:nik_encrypted].present? && !member_data[:nik_encrypted].start_with?('000000')
            attrs[:nik_encrypted] = member_data[:nik_encrypted]
          end

          if member.update(attrs)
            saved_count += 1
          else
            errors << "#{member_data[:position]}: #{member.errors.full_messages.join(', ')}"
          end
        rescue ActiveRecord::RecordNotFound
          # Ignore
        end
      else
        # CREATE New Member
        # Check against existing members in DB (global)
        if Member.exists?(nik_encrypted: member_data[:nik_encrypted])
          duplicate = Member.find_by(nik_encrypted: member_data[:nik_encrypted])
          unit_name = duplicate.party_unit&.name || 'Unit lain'
          errors << "#{member_data[:position]} (#{member_data[:full_name]}): NIK sudah terdaftar di #{unit_name}"
          next
        end

        member = @party_unit.members.build(
          full_name: member_data[:full_name],
          nik_encrypted: member_data[:nik_encrypted],
          phone_encrypted: member_data[:phone_encrypted],
          position: member_data[:position],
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
      # Track if filled by a parent unit (DPP/DPW helping lower unit)
      if current_user.party_unit != @party_unit && current_user.can_manage_unit?(@party_unit)
        @party_unit.update(kepengurusan_filled_by: current_user.party_unit)
      end

      # Auto-create SK request if kepengurusan is complete and no SK yet
      if @party_unit.kepengurusan_complete? && @party_unit.sk_status_no_sk?
        SkRequest.create!(
          party_unit: @party_unit,
          requested_by: current_user
        )
        @party_unit.update!(sk_status: :sk_requested)
        Notification.notify_sk_requested(party_unit: @party_unit, requested_by: current_user)
      end

      redirect_to dashboard_path, notice: "#{saved_count} anggota kepengurusan berhasil disimpan."
    end
  end

  def edit
    # @member is set by before_action
  end

  def update
    attrs_to_update = {
      full_name: member_params[:full_name],
      phone_encrypted: member_params[:phone_encrypted]
    }

    # Only update NIK if provided and not a dummy NIK
    if member_params[:nik_encrypted].present? && !member_params[:nik_encrypted].start_with?('000000')
      attrs_to_update[:nik_encrypted] = member_params[:nik_encrypted]
    end

    if @member.update(attrs_to_update)
      redirect_to dashboard_path, notice: 'Data pengurus berhasil diperbarui.'
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @member.destroy
    redirect_to dashboard_path, notice: 'Anggota berhasil dihapus.'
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
