class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :parties, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
  normalizes :name, with: ->(name) { name.squish.presence }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true

  def display_name
    name.presence || email_address.split("@").first
  end
end
