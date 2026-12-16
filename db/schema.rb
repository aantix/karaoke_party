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

ActiveRecord::Schema[8.1].define(version: 2026_12_08_190000) do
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

  create_table "guests", force: :cascade do |t|
    t.integer "party_id", null: false
    t.string "name", null: false
    t.string "token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id"], name: "index_guests_on_party_id"
    t.index ["token"], name: "index_guests_on_token", unique: true
  end

  create_table "jukebox_tracks", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "guest_id", null: false
    t.string "video_id", null: false
    t.string "title", null: false
    t.string "channel"
    t.string "thumbnail_url"
    t.string "duration"
    t.string "status", default: "queued", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["guest_id"], name: "index_jukebox_tracks_on_guest_id"
    t.index ["party_id", "status"], name: "index_jukebox_tracks_on_party_id_and_status"
    t.index ["party_id"], name: "index_jukebox_tracks_on_party_id"
  end

  create_table "parties", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.string "code", null: false
    t.text "vibe"
    t.string "playlist_url"
    t.string "phase", default: "jukebox", null: false
    t.integer "phase_seq", default: 0, null: false
    t.datetime "phase_started_at"
    t.bigint "current_performance_id"
    t.boolean "roasts_enabled", default: true, null: false
    t.string "roast_level", default: "spicy", null: false
    t.boolean "camera_enabled", default: true, null: false
    t.boolean "voice_enabled", default: true, null: false
    t.boolean "photo_roasts", default: false, null: false
    t.integer "break_seconds", default: 45, null: false
    t.json "banter"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "location"
    t.json "social_networks"
    t.boolean "album_private", default: false, null: false
    t.index ["code"], name: "index_parties_on_code", unique: true
    t.index ["user_id"], name: "index_parties_on_user_id"
  end

  create_table "performances", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "guest_id", null: false
    t.string "video_id", null: false
    t.string "title", null: false
    t.string "channel"
    t.string "thumbnail_url"
    t.string "duration"
    t.text "note"
    t.string "status", default: "queued", null: false
    t.integer "round", default: 1, null: false
    t.datetime "bumped_at"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.text "intro_line"
    t.json "verdict"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["guest_id"], name: "index_performances_on_guest_id"
    t.index ["party_id", "status"], name: "index_performances_on_party_id_and_status"
    t.index ["party_id"], name: "index_performances_on_party_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "shouts", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "guest_id"
    t.string "body", null: false
    t.string "source", default: "guest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["guest_id"], name: "index_shouts_on_guest_id"
    t.index ["party_id"], name: "index_shouts_on_party_id"
  end

  create_table "snaps", force: :cascade do |t|
    t.integer "party_id", null: false
    t.integer "performance_id"
    t.string "kind", default: "photo", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["party_id"], name: "index_snaps_on_party_id"
    t.index ["performance_id"], name: "index_snaps_on_performance_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "guests", "parties"
  add_foreign_key "jukebox_tracks", "guests"
  add_foreign_key "jukebox_tracks", "parties"
  add_foreign_key "parties", "users"
  add_foreign_key "performances", "guests"
  add_foreign_key "performances", "parties"
  add_foreign_key "sessions", "users"
  add_foreign_key "shouts", "guests"
  add_foreign_key "shouts", "parties"
  add_foreign_key "snaps", "parties"
  add_foreign_key "snaps", "performances"
end
