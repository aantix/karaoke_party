class Shout < ApplicationRecord
  include RefreshesParty

  belongs_to :party
  belongs_to :guest, optional: true

  scope :recent, -> { order(created_at: :desc, id: :desc) }

  normalizes :body, with: ->(body) { body.squish }
  validates :body, presence: true, length: { maximum: 140 }
  validates :source, inclusion: { in: %w[guest mc] }

  def author
    source == "mc" ? "The MC" : (guest&.name || "Someone")
  end
end
