class CreatePartyTables < ActiveRecord::Migration[8.1]
  def change
    create_table :parties do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.string :code, null: false
      t.text :vibe
      t.string :playlist_url
      t.string :phase, null: false, default: "jukebox"
      t.integer :phase_seq, null: false, default: 0
      t.datetime :phase_started_at
      t.bigint :current_performance_id
      t.boolean :roasts_enabled, null: false, default: true
      t.string :roast_level, null: false, default: "spicy"
      t.boolean :camera_enabled, null: false, default: true
      t.boolean :voice_enabled, null: false, default: true
      t.boolean :photo_roasts, null: false, default: false
      t.integer :break_seconds, null: false, default: 45
      t.json :banter
      t.timestamps
    end
    add_index :parties, :code, unique: true

    create_table :guests do |t|
      t.references :party, null: false, foreign_key: true
      t.string :name, null: false
      t.string :token, null: false
      t.timestamps
    end
    add_index :guests, :token, unique: true

    create_table :performances do |t|
      t.references :party, null: false, foreign_key: true
      t.references :guest, null: false, foreign_key: true
      t.string :video_id, null: false
      t.string :title, null: false
      t.string :channel
      t.string :thumbnail_url
      t.string :duration
      t.text :note
      t.string :status, null: false, default: "queued"
      t.integer :round, null: false, default: 1
      t.datetime :bumped_at
      t.datetime :started_at
      t.datetime :finished_at
      t.text :intro_line
      t.json :verdict
      t.timestamps
    end
    add_index :performances, [ :party_id, :status ]

    create_table :jukebox_tracks do |t|
      t.references :party, null: false, foreign_key: true
      t.references :guest, null: false, foreign_key: true
      t.string :video_id, null: false
      t.string :title, null: false
      t.string :channel
      t.string :thumbnail_url
      t.string :duration
      t.string :status, null: false, default: "queued"
      t.timestamps
    end
    add_index :jukebox_tracks, [ :party_id, :status ]

    create_table :snaps do |t|
      t.references :party, null: false, foreign_key: true
      t.references :performance, foreign_key: true
      t.string :kind, null: false, default: "photo"
      t.timestamps
    end

    create_table :shouts do |t|
      t.references :party, null: false, foreign_key: true
      t.references :guest, foreign_key: true
      t.string :body, null: false
      t.string :source, null: false, default: "guest"
      t.timestamps
    end
  end
end
