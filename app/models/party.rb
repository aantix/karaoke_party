class Party < ApplicationRecord
  PHASES = %w[jukebox callup singing roast interstitial].freeze
  PHASE_SECONDS = { "callup" => 25, "roast" => 24, "interstitial" => 16 }.freeze
  ROAST_LEVELS = %w[mild spicy savage].freeze
  SOCIAL_NETWORKS = { "x" => "X", "instagram" => "Instagram", "tiktok" => "TikTok", "facebook" => "Facebook" }.freeze
  BREAK_CHOICES = { "Straight to the next singer" => 10, "A quick breather (45 seconds)" => 45,
                    "About one song (3 minutes)" => 180, "A long dance break (6 minutes)" => 360 }.freeze

  CODE_ADJECTIVES = %w[funky groovy golden electric velvet cosmic neon rowdy sparkly disco midnight turbo
                       wild fancy jazzy salty spicy mighty glitter smooth].freeze
  CODE_NOUNS = %w[llama tiger falcon panda mango diva rocket cactus walrus banjo comet unicorn lobster yeti
                  moose flamingo otter penguin tornado legend].freeze

  belongs_to :user
  belongs_to :current_performance, class_name: "Performance", optional: true
  has_many :guests, dependent: :destroy
  has_many :performances, dependent: :destroy
  has_many :jukebox_tracks, dependent: :destroy
  has_many :snaps, dependent: :destroy
  has_many :shouts, dependent: :destroy

  broadcasts_refreshes

  normalizes :name, with: ->(name) { name.squish }
  normalizes :playlist_url, with: ->(url) { url.strip.presence }
  normalizes :location, with: ->(location) { location.squish.presence }
  normalizes :social_networks, with: ->(networks) { Array(networks).map(&:to_s).select { |network| SOCIAL_NETWORKS.key?(network) }.uniq }

  before_validation :assign_code, on: :create

  validates :name, presence: true, length: { maximum: 60 }
  validates :code, presence: true, uniqueness: true
  validates :phase, inclusion: { in: PHASES }
  validates :roast_level, inclusion: { in: ROAST_LEVELS }
  validates :break_seconds, numericality: { only_integer: true, in: 5..900 }
  validates :vibe, length: { maximum: 500 }
  validates :location, length: { maximum: 80 }
  validate :playlist_must_be_a_youtube_playlist

  def playlist_id
    return if playlist_url.blank?
    playlist_url[/[?&]list=([\w-]{10,})/, 1] || playlist_url[/\A((?:PL|UU|OL|FL|RD)[\w-]{10,})\z/, 1]
  end

  # The host's answer to "can highlights from this party be posted?", network by network.
  def social_networks
    Array(super)
  end

  def shareable_on?(network)
    social_networks.include?(network.to_s)
  end

  def social_network_names
    social_networks.map { |network| SOCIAL_NETWORKS[network] }
  end

  def queue
    performances.queued.in_queue_order
  end

  def next_performance
    queue.first
  end

  def next_jukebox_track
    jukebox_tracks.queued.order(:created_at, :id).first
  end

  # How long the stage should wait before moving this phase along on its own.
  # Zero means "wait for something to happen" (a song ending, a guest signing up).
  def auto_advance_seconds
    case phase
    when "jukebox" then next_performance ? break_seconds : 0
    when "singing" then 0
    else PHASE_SECONDS.fetch(phase)
    end
  end

  # The one place the party moves forward. `from` is the phase the stage believes
  # it is in, so a late or duplicate request can never skip a step.
  def advance!(from:, event: "timer")
    after = nil
    moved = with_lock do
      next false unless phase == from.to_s

      case phase
      when "jukebox"
        performance = next_performance
        next false unless performance
        performance.update!(status: "called", intro_line: performance.intro_line.presence || Mc::Canned.intro(performance))
        enter!("callup", performance)
      when "callup"
        if event.in?(%w[skip failed])
          drop_current!(event)
        else
          current_performance.update!(status: "singing", started_at: Time.current)
          after = :verdict
          enter!("singing", current_performance)
        end
      when "singing"
        if event.in?(%w[skip failed])
          drop_current!(event)
        else
          current_performance.finish!
          enter!("roast", current_performance)
        end
      when "roast"
        enter!("interstitial", current_performance)
      when "interstitial"
        after = :banter
        enter!("jukebox", nil)
      end
      true
    end

    case after
    when :verdict then GenerateVerdictJob.set(wait: photo_roasts? ? 35.seconds : 1.second).perform_later(current_performance)
    when :banter then GenerateBanterJob.perform_later(self)
    end
    moved
  end

  def banter_lines
    lines = Array(banter).map(&:to_s).reject(&:blank?)
    lines.size >= 5 ? lines.first(5) : (lines + Mc::Canned.banter(self, seed: id + phase_seq)).first(5)
  end

  # Which of the current singer's lines the MC speaks in this phase, if any.
  def voice_kind
    { "callup" => "intro", "roast" => "verdict" }[phase] if current_performance
  end

  def say_text
    voice_kind ? current_performance.voice_text(voice_kind) : ""
  end

  private
    def enter!(new_phase, performance)
      update!(phase: new_phase, phase_seq: phase_seq + 1, phase_started_at: Time.current, current_performance: performance)
    end

    def drop_current!(event)
      performance = current_performance
      performance&.update!(status: "skipped", finished_at: Time.current)
      if event == "failed" && performance
        shouts.create!(source: "mc", body: "Technical difficulties! #{performance.singer_name}'s track wouldn't play. Pick another version and get back in line.")
      end
      enter!("jukebox", nil)
    end

    def assign_code
      return if code.present?
      loop do
        self.code = "#{CODE_ADJECTIVES.sample}-#{CODE_NOUNS.sample}-#{rand(10..99)}"
        break unless Party.exists?(code: code)
      end
    end

    def playlist_must_be_a_youtube_playlist
      return if playlist_url.blank? || playlist_id.present?
      errors.add(:playlist_url, "needs to be a YouTube playlist link (it should contain list=...)")
    end
end
