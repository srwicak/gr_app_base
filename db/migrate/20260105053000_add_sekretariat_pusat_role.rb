# frozen_string_literal: true

class AddSekretariatPusatRole < ActiveRecord::Migration[8.0]
  def up
    # Update role enum to insert sekretariat_pusat between ketua_umum and admin
    # Old: super_admin(0), ketua_umum(1), admin(2), pengurus_inti(3), pengurus(4), staff(5)
    # New: super_admin(0), ketua_umum(1), sekretariat_pusat(2), admin(3), pengurus_inti(4), pengurus(5), staff(6)

    # Shift existing roles 2-5 to 3-6
    execute <<-SQL
      -- Use temporary values to avoid conflicts
      UPDATE users SET role = 16 WHERE role = 5; -- staff -> temp
      UPDATE users SET role = 15 WHERE role = 4; -- pengurus -> temp
      UPDATE users SET role = 14 WHERE role = 3; -- pengurus_inti -> temp
      UPDATE users SET role = 13 WHERE role = 2; -- admin -> temp
    SQL

    execute <<-SQL
      -- Move to final values
      UPDATE users SET role = 6 WHERE role = 16; -- temp -> staff
      UPDATE users SET role = 5 WHERE role = 15; -- temp -> pengurus
      UPDATE users SET role = 4 WHERE role = 14; -- temp -> pengurus_inti
      UPDATE users SET role = 3 WHERE role = 13; -- temp -> admin
    SQL

    # Update column comment
    change_column_comment :users, :role,
                          '0=super_admin, 1=ketua_umum, 2=sekretariat_pusat, 3=admin, 4=pengurus_inti, 5=pengurus, 6=staff'
  end

  def down
    # Shift roles back
    execute <<-SQL
      UPDATE users SET role = 12 WHERE role = 3; -- admin -> temp
      UPDATE users SET role = 13 WHERE role = 4; -- pengurus_inti -> temp
      UPDATE users SET role = 14 WHERE role = 5; -- pengurus -> temp
      UPDATE users SET role = 15 WHERE role = 6; -- staff -> temp
    SQL

    execute <<-SQL
      UPDATE users SET role = 2 WHERE role = 12;
      UPDATE users SET role = 3 WHERE role = 13;
      UPDATE users SET role = 4 WHERE role = 14;
      UPDATE users SET role = 5 WHERE role = 15;
    SQL

    # Remove any sekretariat_pusat users (role=2 in new schema) - convert to admin
    execute 'UPDATE users SET role = 2 WHERE role = 2'

    change_column_comment :users, :role,
                          '0=super_admin, 1=ketua_umum, 2=admin, 3=pengurus_inti, 4=pengurus, 5=staff'
  end
end
