# Turns what a guest typed into a ranked list of playable videos.
#   Youtube::Search.new("dancing queen", kind: "karaoke").results
# Karaoke searches add the word "karaoke" and float Sound Choice and Sunfly tracks to the top.
module Youtube
  class Search
    Result = Data.define(:video_id, :title, :channel, :duration, :thumbnail_url, :preferred)

    KINDS = %w[karaoke jukebox].freeze
    LIMIT = 12
    CHECKED = 20 # how many top candidates get an embeddability check
    CACHE_FOR = 14.days

    # "SC" only counts in capitals, as its own word, so "Scorpions" or "disco" don't match.
    PREFERRED_BRANDS = /sound\s?choice|sunfly/i
    PREFERRED_INITIALS = /(?<![A-Za-z])SC(?![A-Za-z])/
    KNOWN_KARAOKE_BRANDS = /karafun|sing king|stingray|zoom karaoke|party tyme|karaoke version|cc karaoke|ameritz|easy karaoke|karaoke hits/i

    # Tests (or an offline demo) can swap in a stand-in for the real YouTube client.
    cattr_accessor :client_override

    def initialize(query, kind: "karaoke", client: client_override || Client.new)
      @query = query.to_s.squish.first(100)
      @kind = KINDS.include?(kind.to_s) ? kind.to_s : "karaoke"
      @client = client
    end

    def results
      return [] if @query.blank?

      cached = Rails.cache.read(cache_key)
      return cached if cached

      found = rank(gather)
      Rails.cache.write(cache_key, found, expires_in: CACHE_FOR) if found.any?
      found
    end

    def terms
      return @query unless karaoke?
      @query.match?(/karaoke/i) ? @query : "#{@query} karaoke"
    end

    private
      # A plain karaoke search rarely surfaces the pro labels on page one, so two side
      # lookups go hunting for them. Only versions of the song that was asked for are kept.
      def gather
        return @client.search(terms) unless karaoke?

        main, *extras = [
          Thread.new { @client.search(terms) },
          Thread.new { @client.search("#{terms} sound choice", official: false) },
          Thread.new { @client.search("#{terms} sunfly", official: false) }
        ].map { |thread| Array(thread.value) }

        main + extras.flatten.select { |video| preferred?(video) && same_song?(video) }
      end

      def same_song?(video)
        title = video[:title].to_s.downcase
        words = @query.downcase.scan(/[[:alnum:]']+/).reject { |word| word.length < 3 || word == "karaoke" }
        words.any? && words.all? { |word| title.include?(word) }
      end

      def karaoke?
        @kind == "karaoke"
      end

      def cache_key
        [ "youtube-search", "v1", @kind, @query.downcase ]
      end

      def rank(raw)
        candidates = raw.uniq { |video| video[:video_id] }.select { |video| playable_length?(video[:duration]) }
        candidates = candidates.reject { |video| audio_only?(video) } if karaoke?
        ordered = karaoke? ? candidates.each_with_index.sort_by { |video, index| [ -score(video), index ] }.map(&:first) : candidates

        playable(ordered.first(CHECKED)).first(LIMIT).map do |video|
          Result.new(video_id: video[:video_id], title: video[:title], channel: video[:channel], duration: video[:duration],
                     thumbnail_url: video[:thumbnail_url], preferred: karaoke? && preferred?(video))
        end
      end

      # Only videos that are allowed to play inside another website are any use to the stage.
      def playable(videos)
        videos.map { |video| Thread.new { video if @client.embeddable?(video[:video_id]) } }.filter_map(&:value)
      end

      def score(video)
        text = "#{video[:title]} #{video[:channel]}"
        points = 0
        points += 100 if preferred?(video)
        points += 30 if text.match?(KNOWN_KARAOKE_BRANDS)
        points -= 50 unless text.match?(/karaoke|instrumental|sing[- ]?along|backing track/i)
        points
      end

      def preferred?(video)
        text = "#{video[:title]} #{video[:channel]}"
        text.match?(PREFERRED_BRANDS) || text.match?(PREFERRED_INITIALS)
      end

      # YouTube's auto-generated "Artist - Topic" channels are album audio over a still image: no lyrics on screen.
      def audio_only?(video)
        video[:channel].to_s.match?(/ - Topic\z/)
      end

      # Drops shorts, preview clips, hour-long compilations and live streams (which have no length at all).
      def playable_length?(duration)
        return true if duration.nil? && !karaoke? # the official API sometimes omits lengths
        return false if duration.nil?
        seconds = duration.split(":").map(&:to_i).reduce(0) { |total, part| total * 60 + part }
        seconds.between?(karaoke? ? 90 : 45, karaoke? ? 12.minutes : 15.minutes)
      end
  end
end
