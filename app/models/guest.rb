class Guest < ApplicationRecord
  belongs_to :party
  has_many :performances, dependent: :destroy
  has_many :jukebox_tracks, dependent: :destroy
  has_many :shouts, dependent: :nullify

  has_secure_token :token

  normalizes :name, with: ->(name) { name.squish }
  validates :name, presence: true, length: { maximum: 24 }

  # The shared screen has no cookie to remember people by, so singers there are matched by name.
  def self.named(name)
    cleaned = name.to_s.squish
    where("LOWER(name) = ?", cleaned.downcase).first || create(name: cleaned)
  end
end
