class Snap < ApplicationRecord
  include RefreshesParty

  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze
  VIDEO_TYPES = %w[video/webm video/mp4 video/quicktime].freeze
  MAX_BYTES = 20.megabytes

  belongs_to :party
  belongs_to :performance, optional: true
  has_one_attached :media

  scope :photos, -> { where(kind: "photo") }
  scope :recent, -> { order(created_at: :desc, id: :desc) }

  before_validation :set_kind_from_media
  validate :media_is_a_small_photo_or_clip

  def video?
    kind == "video"
  end

  private
    def base_type
      media.blob&.content_type.to_s.split(";").first
    end

    def set_kind_from_media
      self.kind = VIDEO_TYPES.include?(base_type) ? "video" : "photo" if media.attached?
    end

    def media_is_a_small_photo_or_clip
      return errors.add(:media, "is missing") unless media.attached?
      errors.add(:media, "must be a photo or short video") unless (PHOTO_TYPES + VIDEO_TYPES).include?(base_type)
      errors.add(:media, "is too large") if media.blob.byte_size > MAX_BYTES
    end
end
