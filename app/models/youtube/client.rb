require "net/http"

# Fetches raw YouTube search results. Uses the official Data API when YOUTUBE_API_KEY is set
# (about 100 searches a day on the free quota) and falls back to reading the public
# results page when there is no key or the quota runs out.
module Youtube
  class Client
    API_URL = "https://www.googleapis.com/youtube/v3".freeze
    RESULTS_URL = "https://www.youtube.com/results".freeze
    VIDEOS_ONLY = "EgIQAQ==".freeze # YouTube's own filter token for "type: video"
    PLAYLISTS_ONLY = "EgIQAw==".freeze # and for "type: playlist"

    def initialize(api_key: ENV["YOUTUBE_API_KEY"].presence)
      @api_key = api_key
    end

    # Returns an array of hashes: video_id, title, channel, duration ("3:45" or nil), thumbnail_url.
    # Pass official: false to skip the quota-limited API for a lookup that is only a nice-to-have.
    def search(terms, official: true)
      return page_search(terms) unless @api_key && official

      begin
        api_search(terms)
      rescue StandardError => error
        Rails.logger.warn("[YouTube] API search failed (#{error.message}); reading the results page instead")
        page_search(terms)
      end
    rescue StandardError => error
      Rails.logger.warn("[YouTube] search failed: #{error.class}: #{error.message}")
      []
    end

    # Public playlists matching a few words, for the host to pick dance floor music from.
    # Returns hashes: playlist_id, title, channel, video_count (may be nil), thumbnail_url, samples.
    def playlists(terms)
      return page_playlists(terms) unless @api_key

      begin
        api_playlists(terms)
      rescue StandardError => error
        Rails.logger.warn("[YouTube] API playlist search failed (#{error.message}); reading the results page instead")
        page_playlists(terms)
      end
    rescue StandardError => error
      Rails.logger.warn("[YouTube] playlist search failed: #{error.class}: #{error.message}")
      []
    end

    # Private and deleted playlists answer 404 here; they would load as an empty player on the stage.
    def playlist_available?(playlist_id)
      oembed_ok?("https://www.youtube.com/playlist?list=#{playlist_id}")
    end

    # Channel owners can switch off playback on other websites, and several big karaoke
    # labels do. YouTube's oEmbed endpoint answers 401 for those videos. When the check
    # itself fails we assume the video is fine and let the stage find out.
    def embeddable?(video_id)
      oembed_ok?("https://www.youtube.com/watch?v=#{video_id}")
    end

    def self.parse_playlists_page(html)
      json = html[/var ytInitialData\s*=\s*(\{.*?\});\s*<\/script>/m, 1] or return []
      data = JSON.parse(json)

      newer = collect(data, "lockupViewModel").filter_map { |list| playlist_from_lockup(list) }
      older = collect(data, "playlistRenderer").filter_map { |list| playlist_from_renderer(list) }
      newer + older
    rescue JSON::ParserError
      []
    end

    def self.playlist_from_lockup(list)
      id = list["contentId"]
      metadata = list.dig("metadata", "lockupMetadataViewModel") || {}
      title = metadata.dig("title", "content")
      return unless id.present? && title && list["contentType"].to_s.include?("PLAYLIST")

      rows = collect(metadata["metadata"], "content").grep(String)
      count = collect(list["contentImage"], "thumbnailBadgeViewModel").filter_map { |badge| badge["text"] if badge.is_a?(Hash) }
                .filter_map { |text| text[/([\d,]+)\s+videos?/, 1] }.first
      thumbnail = collect(list["contentImage"], "sources").flatten.filter_map { |source| source["url"] if source.is_a?(Hash) }.first

      { playlist_id: id, title: title, channel: rows.first,
        video_count: count&.delete(",")&.to_i, thumbnail_url: thumbnail,
        samples: rows.filter_map { |row| row[/\A(.+) · \d+(:\d\d)+\z/, 1] }.first(2) }
    end

    def self.playlist_from_renderer(list)
      id = list["playlistId"]
      title = list.dig("title", "simpleText") || list.dig("title", "runs", 0, "text")
      return unless id.present? && title

      { playlist_id: id, title: title,
        channel: list.dig("shortBylineText", "runs", 0, "text") || list.dig("longBylineText", "runs", 0, "text"),
        video_count: list["videoCount"]&.to_s&.delete(",")&.to_i,
        thumbnail_url: collect(list["thumbnails"], "url").grep(String).first,
        samples: [] }
    end

    # YouTube serves two page layouts for the same search (an older "videoRenderer"
    # shape and a newer "lockupViewModel" one), so both are read.
    def self.parse_results_page(html)
      json = html[/var ytInitialData\s*=\s*(\{.*?\});\s*<\/script>/m, 1] || html[/ytInitialData"\]\s*=\s*(\{.*?\});/m, 1]
      return [] unless json

      data = JSON.parse(json)
      videos = collect(data, "videoRenderer").filter_map { |video| from_renderer(video) }
      videos = collect(data, "lockupViewModel").filter_map { |video| from_lockup(video) } if videos.empty?
      videos
    rescue JSON::ParserError
      []
    end

    def self.from_renderer(video)
      id = video["videoId"]
      title = video.dig("title", "runs", 0, "text") || video.dig("title", "simpleText")
      return unless id && title

      { video_id: id, title: title,
        channel: video.dig("ownerText", "runs", 0, "text") || video.dig("longBylineText", "runs", 0, "text"),
        duration: video.dig("lengthText", "simpleText"),
        thumbnail_url: "https://i.ytimg.com/vi/#{id}/mqdefault.jpg" }
    end

    def self.from_lockup(video)
      id = video["contentId"]
      metadata = video.dig("metadata", "lockupMetadataViewModel") || {}
      title = metadata.dig("title", "content")
      return unless id.to_s.match?(/\A[\w-]{11}\z/) && title && video["contentType"].to_s.include?("VIDEO")

      channel = metadata.dig("image", "decoratedAvatarViewModel", "a11yLabel").to_s[/\AGo to channel (.+)\z/, 1] ||
                collect(metadata["metadata"], "text").filter_map { |text| text["content"] if text.is_a?(Hash) }.first
      duration = collect(video["contentImage"], "thumbnailBadgeViewModel")
                   .filter_map { |badge| badge["text"] if badge.is_a?(Hash) }.grep(/\A\d+(:\d\d)+\z/).first

      { video_id: id, title: title, channel: channel, duration: duration,
        thumbnail_url: "https://i.ytimg.com/vi/#{id}/mqdefault.jpg" }
    end

    # Every value stored under `key`, anywhere in the nested page data.
    def self.collect(node, key, found = [])
      case node
      when Hash
        found << node[key] if node.key?(key)
        node.each_value { |value| collect(value, key, found) }
      when Array
        node.each { |value| collect(value, key, found) }
      end
      found
    end

    def self.iso_duration(iso)
      match = iso.to_s.match(/\APT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?\z/) or return nil
      hours, minutes, seconds = match.captures.map(&:to_i)
      hours.positive? ? format("%d:%02d:%02d", hours, minutes, seconds) : format("%d:%02d", minutes, seconds)
    end

    private
      def api_search(terms)
        found = get_json("#{API_URL}/search", part: "snippet", type: "video", videoEmbeddable: "true",
                                             maxResults: 25, q: terms, key: @api_key)
        items = Array(found["items"])
        durations = durations_for(items.map { |item| item.dig("id", "videoId") }.compact)

        items.filter_map do |item|
          id = item.dig("id", "videoId") or next
          {
            video_id: id,
            title: CGI.unescapeHTML(item.dig("snippet", "title").to_s),
            channel: CGI.unescapeHTML(item.dig("snippet", "channelTitle").to_s),
            duration: durations[id],
            thumbnail_url: item.dig("snippet", "thumbnails", "medium", "url") || "https://i.ytimg.com/vi/#{id}/mqdefault.jpg"
          }
        end
      end

      def api_playlists(terms)
        found = get_json("#{API_URL}/search", part: "snippet", type: "playlist", maxResults: 20, q: terms, key: @api_key)
        items = Array(found["items"])
        ids = items.filter_map { |item| item.dig("id", "playlistId") }
        counts = ids.empty? ? {} : Array(get_json("#{API_URL}/playlists", part: "contentDetails", id: ids.join(","), maxResults: 50, key: @api_key)["items"])
                                     .to_h { |item| [ item["id"], item.dig("contentDetails", "itemCount") ] }

        items.filter_map do |item|
          id = item.dig("id", "playlistId") or next
          { playlist_id: id, title: CGI.unescapeHTML(item.dig("snippet", "title").to_s),
            channel: CGI.unescapeHTML(item.dig("snippet", "channelTitle").to_s), video_count: counts[id],
            thumbnail_url: item.dig("snippet", "thumbnails", "medium", "url"), samples: [] }
        end
      end

      def page_playlists(terms)
        self.class.parse_playlists_page(results_page(terms, PLAYLISTS_ONLY))
      end

      def oembed_ok?(url)
        uri = URI("https://www.youtube.com/oembed?#{URI.encode_www_form(url: url, format: 'json')}")
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 3, read_timeout: 4) { |http| http.get(uri.request_uri) }
        !response.code.in?(%w[401 403 404])
      rescue StandardError
        true # can't tell; let the stage find out
      end

      def durations_for(ids)
        return {} if ids.empty?
        details = get_json("#{API_URL}/videos", part: "contentDetails", id: ids.join(","), key: @api_key)
        Array(details["items"]).to_h { |item| [ item["id"], self.class.iso_duration(item.dig("contentDetails", "duration")) ] }
      rescue StandardError
        {}
      end

      def page_search(terms)
        self.class.parse_results_page(results_page(terms, VIDEOS_ONLY))
      end

      def results_page(terms, filter)
        get("#{RESULTS_URL}?#{URI.encode_www_form(search_query: terms, sp: filter, hl: 'en')}",
            "User-Agent" => "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36",
            "Accept-Language" => "en-US,en;q=0.9",
            "Cookie" => "CONSENT=YES+1; SOCS=CAI").force_encoding("UTF-8")
      end

      def get_json(url, **params)
        JSON.parse(get("#{url}?#{URI.encode_www_form(params)}"))
      end

      def get(url, headers = {})
        uri = URI(url)
        response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
          http.get(uri.request_uri, headers)
        end
        raise "HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)
        response.body
      end
  end
end
