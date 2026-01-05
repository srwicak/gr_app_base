class UpdateUserRolesForRbac < ActiveRecord::Migration[8.0]
  def up
    # First, map existing roles to new structure
    # Old: admin (0), manager (1), staff (2)
    # New: super_admin (0), ketua_umum (1), admin (2), pengurus_inti (3), pengurus (4), staff (5)
    #
    # Mapping:
    # - admin (0) -> super_admin (0)
    # - manager (1) -> admin (2)
    # - staff (2) -> staff (5)

    # Use temporary values to avoid conflicts
    execute <<-SQL
      -- Update existing users to new role values using temporary numbers
      UPDATE users SET role = 10 WHERE role = 1; -- temp for manager
      UPDATE users SET role = 11 WHERE role = 2; -- temp for staff
      -- admin (0) stays at 0 for super_admin
    SQL

    # Now update to final values
    execute <<-SQL
      UPDATE users SET role = 2 WHERE role = 10; -- manager -> admin
      UPDATE users SET role = 5 WHERE role = 11; -- staff -> staff
    SQL

    # Update column comment
    change_column_comment :users, :role,
                          '0=super_admin, 1=ketua_umum, 2=admin, 3=pengurus_inti, 4=pengurus, 5=staff'
  end

  def down
    # Reverse migration - map back to old structure
    execute <<-SQL
      UPDATE users SET role = 10 WHERE role = 2; -- temp for admin
      UPDATE users SET role = 11 WHERE role = 5; -- temp for staff
    SQL

    execute <<-SQL
      UPDATE users SET role = 1 WHERE role = 10; -- admin -> manager
      UPDATE users SET role = 2 WHERE role = 11; -- staff -> staff
      -- super_admin (0) -> admin (0) stays same
    SQL

    change_column_comment :users, :role, '0=admin, 1=manager, 2=staff'
  end
end
