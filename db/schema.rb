# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.0].define(version: 2026_01_10_003944) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"
  enable_extension "uuid-ossp"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "audit_logs", force: :cascade do |t|
    t.string "action", null: false, comment: "create, update, delete, download"
    t.string "resource_type", null: false, comment: "Model name"
    t.bigint "resource_id", comment: "Resource ID"
    t.jsonb "change_data", default: {}, comment: "Data changes (diff)"
    t.bigint "user_id", comment: "User actor"
    t.string "ip_address", comment: "IP address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action"], name: "index_audit_logs_on_action"
    t.index ["created_at"], name: "index_audit_logs_on_created_at"
    t.index ["resource_type", "resource_id"], name: "index_audit_logs_on_resource_type_and_resource_id"
    t.index ["user_id", "created_at"], name: "index_audit_logs_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "documents", force: :cascade do |t|
    t.string "name", null: false
    t.string "category", null: false, comment: "sk_kepengurusan, domisili, rekening"
    t.integer "document_type", null: false, comment: "Custom enum per tingkatan"
    t.integer "status", default: 0, null: false, comment: "0=pending, 1=approved, 2=rejected"
    t.date "valid_until", comment: "Masa berlaku dokumen"
    t.bigint "party_unit_id", null: false, comment: "Unit pemilik"
    t.bigint "uploaded_by_id", comment: "User uploader"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "validated_by_id", comment: "User who validated this document"
    t.datetime "validated_at", comment: "When document was validated"
    t.text "validation_notes", comment: "Notes from validator"
    t.boolean "is_manually_validated", default: false, null: false, comment: "Manual validation flag"
    t.index ["category"], name: "index_documents_on_category"
    t.index ["is_manually_validated"], name: "index_documents_on_is_manually_validated"
    t.index ["party_unit_id", "category"], name: "index_documents_on_party_unit_id_and_category"
    t.index ["party_unit_id", "status"], name: "index_documents_on_party_unit_id_and_status"
    t.index ["party_unit_id"], name: "index_documents_on_party_unit_id"
    t.index ["status"], name: "index_documents_on_status"
    t.index ["uploaded_by_id"], name: "index_documents_on_uploaded_by_id"
    t.index ["valid_until"], name: "index_documents_on_valid_until"
    t.index ["validated_by_id"], name: "index_documents_on_validated_by_id"
  end

  create_table "exports", force: :cascade do |t|
    t.bigint "party_unit_id", null: false
    t.bigint "requested_by_id", null: false
    t.integer "status", default: 0, null: false
    t.string "export_type", null: false
    t.integer "file_count", default: 0
    t.bigint "file_size", default: 0
    t.text "error_message"
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_exports_on_created_at"
    t.index ["expires_at"], name: "index_exports_on_expires_at"
    t.index ["party_unit_id"], name: "index_exports_on_party_unit_id"
    t.index ["requested_by_id"], name: "index_exports_on_requested_by_id"
    t.index ["status"], name: "index_exports_on_status"
  end

  create_table "members", force: :cascade do |t|
    t.string "full_name", null: false
    t.text "nik_encrypted", null: false, comment: "NIK encrypted with ActiveRecord::Encryption"
    t.text "phone_encrypted", comment: "Phone encrypted"
    t.text "address_encrypted", comment: "Address encrypted"
    t.date "birth_date", null: false
    t.integer "gender", null: false, comment: "0=male, 1=female (parsed from NIK)"
    t.string "position", null: false, comment: "Jabatan dalam kepengurusan"
    t.bigint "party_unit_id", null: false, comment: "Unit partai"
    t.bigint "registered_by_id", comment: "User yang mendaftarkan"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_members_on_created_at"
    t.index ["gender"], name: "index_members_on_gender"
    t.index ["party_unit_id", "gender"], name: "index_members_on_party_unit_id_and_gender"
    t.index ["party_unit_id"], name: "index_members_on_party_unit_id"
    t.index ["registered_by_id"], name: "index_members_on_registered_by_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "user_id", null: false, comment: "Target user"
    t.bigint "party_unit_id", comment: "Related party unit"
    t.bigint "actor_id", comment: "User who triggered the notification"
    t.string "notification_type", null: false, comment: "sk_request, sk_uploaded, sk_approved, etc"
    t.string "title", null: false
    t.text "message"
    t.string "action_url", comment: "URL to navigate when clicked"
    t.jsonb "metadata", default: {}, comment: "Additional data for the notification"
    t.datetime "read_at", comment: "When notification was read"
    t.datetime "dismissed_at", comment: "When notification was dismissed"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_notifications_on_actor_id"
    t.index ["created_at"], name: "index_notifications_on_created_at"
    t.index ["notification_type"], name: "index_notifications_on_notification_type"
    t.index ["party_unit_id"], name: "index_notifications_on_party_unit_id"
    t.index ["read_at"], name: "index_notifications_on_read_at"
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "party_units", force: :cascade do |t|
    t.string "name", null: false, comment: "Nama unit partai"
    t.integer "unit_type", null: false, comment: "0=DPP, 1=DPW, 2=DPD, 3=DPC"
    t.string "region_code", comment: "Kode wilayah untuk link ke regions"
    t.bigint "region_id", comment: "Foreign key ke regions"
    t.bigint "parent_id", comment: "Parent unit (self-referential)"
    t.string "ancestry", comment: "Ancestry path for hierarchy"
    t.integer "ancestry_depth", default: 0, null: false, comment: "Cached depth"
    t.integer "status", default: 0, null: false, comment: "0=draft, 1=submitted, 2=verified, 3=rejected"
    t.integer "target_member_count", comment: "Target jumlah anggota"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "setup_completed_at", comment: "Timestamp when initial user setup was completed"
    t.bigint "setup_completed_by_id", comment: "User who completed the setup"
    t.datetime "last_setup_attempt_at", comment: "Last time setup was attempted (for tracking retries)"
    t.text "address"
    t.string "kp_name"
    t.string "sekjen_name"
    t.integer "sk_status", default: 0, null: false, comment: "0=no_sk, 1=sk_requested, 2=sk_blank_generated, 3=sk_uploaded, 4=sk_approved"
    t.string "sk_prefix"
    t.integer "sk_last_number", default: 0
    t.bigint "kepengurusan_filled_by_id"
    t.index ["ancestry"], name: "index_party_units_on_ancestry"
    t.index ["kepengurusan_filled_by_id"], name: "index_party_units_on_kepengurusan_filled_by_id"
    t.index ["parent_id"], name: "index_party_units_on_parent_id"
    t.index ["region_code", "unit_type"], name: "index_party_units_on_region_code_and_unit_type"
    t.index ["region_code"], name: "index_party_units_on_region_code"
    t.index ["region_id"], name: "index_party_units_on_region_id"
    t.index ["setup_completed_at"], name: "index_party_units_on_setup_completed_at"
    t.index ["sk_status"], name: "index_party_units_on_sk_status"
    t.index ["status"], name: "index_party_units_on_status"
    t.index ["unit_type", "status"], name: "index_party_units_on_unit_type_and_status"
    t.index ["unit_type"], name: "index_party_units_on_unit_type"
  end

  create_table "regions", force: :cascade do |t|
    t.string "code", null: false, comment: "Kode wilayah Kemendagri"
    t.string "name", null: false, comment: "Nama wilayah"
    t.integer "region_type", null: false, comment: "0=Provinsi, 1=Kab/Kota, 2=Kecamatan"
    t.bigint "parent_id", comment: "Parent region (self-referential)"
    t.decimal "latitude", precision: 10, scale: 8, comment: "Koordinat latitude untuk peta"
    t.decimal "longitude", precision: 11, scale: 8, comment: "Koordinat longitude untuk peta"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_regions_on_code", unique: true
    t.index ["parent_id"], name: "index_regions_on_parent_id"
    t.index ["region_type", "parent_id"], name: "index_regions_on_region_type_and_parent_id"
    t.index ["region_type"], name: "index_regions_on_region_type"
  end

  create_table "sk_requests", force: :cascade do |t|
    t.bigint "party_unit_id", null: false
    t.bigint "requested_by_id", null: false
    t.integer "status", default: 0, null: false, comment: "0=pending, 1=downloaded, 2=uploaded, 3=approved"
    t.datetime "downloaded_at", comment: "When DPP downloaded blank SK"
    t.datetime "uploaded_at", comment: "When DPP uploaded signed SK"
    t.datetime "approved_at", comment: "When SK was approved"
    t.text "notes", comment: "Notes from DPP or admin"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sk_number"
    t.date "sk_date"
    t.index ["party_unit_id", "status"], name: "index_sk_requests_on_party_unit_id_and_status"
    t.index ["party_unit_id"], name: "index_sk_requests_on_party_unit_id"
    t.index ["requested_by_id"], name: "index_sk_requests_on_requested_by_id"
    t.index ["status"], name: "index_sk_requests_on_status"
  end

  create_table "sk_templates", force: :cascade do |t|
    t.string "name", null: false, comment: "Template name"
    t.integer "template_type", default: 0, null: false, comment: "0=dpp_template, 1=dpw_template"
    t.string "province_code", comment: "Province code for DPW templates, null for DPP"
    t.text "template_content", comment: "HTML template content"
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["is_active"], name: "index_sk_templates_on_is_active"
    t.index ["template_type", "province_code"], name: "index_sk_templates_on_template_type_and_province_code", unique: true
    t.index ["template_type"], name: "index_sk_templates_on_template_type"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "unit_statistics", force: :cascade do |t|
    t.bigint "party_unit_id", null: false, comment: "Unit partai"
    t.integer "total_members", default: 0, null: false, comment: "Count members"
    t.integer "total_women", default: 0, null: false, comment: "Count women"
    t.integer "total_documents", default: 0, null: false, comment: "Count documents"
    t.integer "completed_documents", default: 0, null: false, comment: "Count approved docs"
    t.decimal "readiness_percentage", precision: 5, scale: 2, default: "0.0", null: false, comment: "Calculated %"
    t.datetime "calculated_at", comment: "Last calculation timestamp"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "total_children", default: 0, null: false
    t.integer "complete_children", default: 0, null: false
    t.boolean "is_successful", default: false, null: false
    t.integer "validated_documents", default: 0, null: false, comment: "Count of validated documents"
    t.integer "total_sk_generated", default: 0, null: false, comment: "Count of SK documents generated"
    t.index ["calculated_at"], name: "index_unit_statistics_on_calculated_at"
    t.index ["party_unit_id"], name: "index_unit_statistics_on_party_unit_id", unique: true
    t.index ["readiness_percentage"], name: "index_unit_statistics_on_readiness_percentage"
  end

  create_table "users", force: :cascade do |t|
    t.string "email"
    t.string "encrypted_password", null: false
    t.string "full_name", null: false
    t.text "nik_encrypted", comment: "NIK encrypted with ActiveRecord::Encryption"
    t.text "phone_encrypted", comment: "Phone encrypted"
    t.text "address_encrypted", comment: "Address encrypted"
    t.integer "role", default: 0, null: false, comment: "0=super_admin, 1=ketua_umum, 2=sekretariat_pusat, 3=admin, 4=pengurus_inti, 5=pengurus, 6=staff"
    t.bigint "party_unit_id", comment: "Unit partai"
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "user_id"
    t.string "whatsapp_number"
    t.string "temp_password"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["party_unit_id"], name: "index_users_on_party_unit_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["role"], name: "index_users_on_role"
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
    t.index ["user_id"], name: "index_users_on_user_id", unique: true
    t.index ["whatsapp_number"], name: "index_users_on_whatsapp_number"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "audit_logs", "users"
  add_foreign_key "documents", "party_units"
  add_foreign_key "documents", "users", column: "uploaded_by_id"
  add_foreign_key "documents", "users", column: "validated_by_id"
  add_foreign_key "exports", "party_units"
  add_foreign_key "exports", "users", column: "requested_by_id"
  add_foreign_key "members", "party_units"
  add_foreign_key "members", "users", column: "registered_by_id"
  add_foreign_key "notifications", "party_units"
  add_foreign_key "notifications", "users"
  add_foreign_key "notifications", "users", column: "actor_id"
  add_foreign_key "party_units", "party_units", column: "kepengurusan_filled_by_id"
  add_foreign_key "party_units", "party_units", column: "parent_id", on_delete: :restrict
  add_foreign_key "party_units", "regions"
  add_foreign_key "party_units", "users", column: "setup_completed_by_id"
  add_foreign_key "regions", "regions", column: "parent_id", on_delete: :cascade
  add_foreign_key "sk_requests", "party_units"
  add_foreign_key "sk_requests", "users", column: "requested_by_id"
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "unit_statistics", "party_units"
  add_foreign_key "users", "party_units"
end
