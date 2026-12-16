class Performance < ApplicationRecord
  include RefreshesParty

  STATUSES = %w[queued called singing done skipped].freeze
  MAX_WAITING_PER_GUEST = 2
  EFFECTS = %w[rain rise confetti fireworks lasers spotlights].freeze
  BANNERS = %w[stamp neon glitch wobble slide].freeze

  belongs_to :party
  belongs_to :guest
  has_many :snaps, dependent: :nullify
  has_one_attached :intro_voice
  has_one_attached :verdict_voice

  store_accessor :verdict, :headline, :roast, :award, :score, :ticker, :effect, :emojis, :colors, :banner, :mode

  scope :queued, -> { where(status: "queued") }
  scope :done, -> { where(status: "done") }
  scope :in_queue_order, -> { order(Arel.sql("bumped_at IS NULL, bumped_at DESC, round ASC, created_at ASC, id ASC")) }

  normalizes :note, with: ->(note) { note.squish.presence }

  validates :video_id, format: { with: /\A[\w-]{11}\z/, message: "doesn't look like a YouTube video" }
  validates :title, presence: true, length: { maximum: 200 }
  validates :note, length: { maximum: 280 }
  validates :status, inclusion: { in: STATUSES }
  validate :guest_has_room_in_line, on: :create

  before_create :assign_round
  after_create_commit -> { GenerateIntroJob.perform_later(self) }

  def singer_name
    guest.name
  end

  # "ABBA - Dancing Queen (Karaoke Version) | Sound Choice" → "ABBA - Dancing Queen"
  def song_name
    cleaned = title.gsub(/[\(\[\{][^\)\]\}]*[\)\]\}]/, " ").split("|").first.to_s
    cleaned = cleaned.gsub(/\b(karaoke( version)?|with lyrics|lyrics?|instrumental|sound ?choice|sunfly|sing king|karafun|hd|hq|4k)\b/i, " ")
    cleaned = cleaned.gsub(/\s+[-–—:]\s*\z/, "").gsub(/\A\s*[-–—:]\s+/, "").squish
    cleaned.presence || title
  end

  def position_in_line
    party.queue.pluck(:id).index(id)&.+(1)
  end

  def bump!
    update!(bumped_at: Time.current)
  end

  # Called the moment the song ends. The MC's verdict has usually been written
  # while they sang; if it hasn't landed, a stock one steps in so the show never stalls.
  def finish!
    update!(status: "done", finished_at: Time.current, verdict: verdict.presence || Mc::Canned.verdict(self))
    party.shouts.create!(source: "mc", body: ticker) if ticker.present?
  end

  VOICE_KINDS = %w[intro verdict].freeze

  # What the MC says out loud: a call-up when the singer is announced, the verdict line after the song.
  def voice_text(kind)
    case kind.to_s
    when "intro" then "Next up: #{singer_name}! #{intro_line}".squish
    when "verdict" then roast.to_s.squish
    else ""
    end
  end

  # Changes whenever the words change, so a stale recording is never played for a rewritten line.
  def voice_digest(kind)
    Digest::SHA256.hexdigest(voice_text(kind))[0, 16]
  end

  # The recording of that line, made on first request and reused after that.
  def voice_for(kind)
    return nil unless kind.to_s.in?(VOICE_KINDS) && Mc::Voice.enabled? && voice_text(kind).present?

    recording = kind.to_s == "intro" ? intro_voice : verdict_voice
    digest = voice_digest(kind)
    return recording if recording.attached? && recording.filename.to_s.include?(digest)

    audio = Mc::Voice.speak(voice_text(kind)) or return nil
    recording.attach(io: StringIO.new(audio), filename: "#{kind}-#{digest}.mp3", content_type: "audio/mpeg", identify: false)
    recording
  end

  def effect_name
    effect.in?(EFFECTS) ? effect : EFFECTS[id % EFFECTS.size]
  end

  def banner_name
    banner.in?(BANNERS) ? banner : BANNERS[id % BANNERS.size]
  end

  def effect_emojis
    Array(emojis).presence || %w[🎤 ✨ 🔥]
  end

  def effect_colors
    Array(colors).presence || %w[#ff2e93 #ffe14d #17e0c7]
  end

  private
    def assign_round
      self.round = guest.performances.where.not(status: "skipped").count + 1
    end

    def guest_has_room_in_line
      return unless guest
      if guest.performances.queued.count >= MAX_WAITING_PER_GUEST
        errors.add(:base, "You already have #{MAX_WAITING_PER_GUEST} songs waiting. Sing one first, then come back for more.")
      end
    end
end
