# Finds public YouTube playlists for the dance floor from a few words ("90s dance party").
#   Youtube::PlaylistSearch.new("90s dance party").results
module Youtube
  class PlaylistSearch
    Result = Data.define(:playlist_id, :title, :channel, :video_count, :thumbnail_url, :samples) do
      def url = "https://www.youtube.com/playlist?list=#{playlist_id}"
    end

    LIMIT = 8
    CHECKED = 12
    SHORTEST_USEFUL = 8 # videos; anything smaller repeats itself within half an hour
    CACHE_FOR = 14.days

    def initialize(query, client: Search.client_override || Client.new)
      @query = query.to_s.squish.first(100)
      @client = client
    end

    def results
      return [] if @query.blank?

      cached = Rails.cache.read(cache_key)
      return cached if cached

      found = pick(@client.playlists(@query))
      Rails.cache.write(cache_key, found, expires_in: CACHE_FOR) if found.any?
      found
    end

    private
      def cache_key
        [ "youtube-playlists", "v1", @query.downcase ]
      end

      def pick(raw)
        candidates = raw.uniq { |list| list[:playlist_id] }.select { |list| usable?(list) }.first(CHECKED)
        available = candidates.map { |list| Thread.new { list if @client.playlist_available?(list[:playlist_id]) } }.filter_map(&:value)
        available.first(LIMIT).map { |list| Result.new(**list.slice(*Result.members)) }
      end

      # Only ordinary playlists ("PL..."): auto-generated mixes change per viewer and often won't load in a player.
      def usable?(list)
        list[:playlist_id].to_s.match?(/\APL[\w-]{10,}\z/) && (list[:video_count].nil? || list[:video_count] >= SHORTEST_USEFUL)
      end
  end
end
