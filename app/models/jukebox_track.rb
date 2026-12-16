class JukeboxTrack < ApplicationRecord
  include RefreshesParty

  STATUSES = %w[queued playing played].freeze
  MAX_WAITING_PER_GUEST = 3

  belongs_to :party
  belongs_to :guest

  scope :queued, -> { where(status: "queued") }

  validates :video_id, format: { with: /\A[\w-]{11}\z/, message: "doesn't look like a YouTube video" }
  validates :title, presence: true, length: { maximum: 200 }
  validates :status, inclusion: { in: STATUSES }
  validate :guest_has_room_in_line, on: :create

  # Only one requested track plays at a time, so starting one retires whatever was on before it.
  def mark!(new_status)
    transaction do
      party.jukebox_tracks.where(status: "playing").where.not(id: id).update_all(status: "played") if new_status == "playing"
      update!(status: new_status)
    end
  end

  private
    def guest_has_room_in_line
      return unless guest
      if guest.jukebox_tracks.queued.count >= MAX_WAITING_PER_GUEST
        errors.add(:base, "You already have #{MAX_WAITING_PER_GUEST} jukebox picks waiting. Let someone else have the aux.")
      end
    end
end
