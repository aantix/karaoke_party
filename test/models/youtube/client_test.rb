require "test_helper"

class Youtube::ClientTest < ActiveSupport::TestCase
  def page(data)
    "<html><script>var ytInitialData = #{data.to_json};</script></html>"
  end

  test "reads YouTube's classic results layout" do
    html = page(contents: { sections: [ { items: [
      { videoRenderer: { videoId: "abcdefghijk", title: { runs: [ { text: "ABBA - Dancing Queen (Karaoke)" } ] },
                         ownerText: { runs: [ { text: "Sing King" } ] }, lengthText: { simpleText: "3:51" } } },
      { channelRenderer: { title: "not a video" } },
      { videoRenderer: { videoId: "livestream01", title: { runs: [ { text: "24/7 karaoke stream" } ] } } }
    ] } ] })

    results = Youtube::Client.parse_results_page(html)
    assert_equal 2, results.size
    assert_equal({ video_id: "abcdefghijk", title: "ABBA - Dancing Queen (Karaoke)", channel: "Sing King", duration: "3:51",
                   thumbnail_url: "https://i.ytimg.com/vi/abcdefghijk/mqdefault.jpg" }, results.first)
    assert_nil results.last[:duration]
  end

  test "reads YouTube's newer results layout" do
    html = page(contents: [ { lockupViewModel: {
      contentId: "OrzwhCpSDUA", contentType: "LOCKUP_CONTENT_TYPE_VIDEO",
      contentImage: { thumbnailViewModel: { overlays: [ { thumbnailBottomOverlayViewModel: { badges: [ { thumbnailBadgeViewModel: { text: "3:58" } } ] } } ] } },
      metadata: { lockupMetadataViewModel: { title: { content: "Dancing Queen - Karaoke" },
                                             image: { decoratedAvatarViewModel: { a11yLabel: "Go to channel Zoom Karaoke" } } } }
    } }, { lockupViewModel: { contentId: "PLsomeplaylist", contentType: "LOCKUP_CONTENT_TYPE_PLAYLIST", metadata: {} } } ])

    assert_equal [ { video_id: "OrzwhCpSDUA", title: "Dancing Queen - Karaoke", channel: "Zoom Karaoke", duration: "3:58",
                     thumbnail_url: "https://i.ytimg.com/vi/OrzwhCpSDUA/mqdefault.jpg" } ], Youtube::Client.parse_results_page(html)
  end

  test "reads playlist search results in both of YouTube's layouts" do
    html = page(contents: [
      { lockupViewModel: {
        contentId: "PLvZVm5v9C-k_oUkgi2d8I2y3nTL7jrZBx", contentType: "LOCKUP_CONTENT_TYPE_PLAYLIST",
        contentImage: { collectionThumbnailViewModel: { primaryThumbnail: { thumbnailViewModel: {
          image: { sources: [ { url: "https://i.ytimg.com/vi/pSVbF6DGH9U/hq720.jpg" } ] },
          overlays: [ { thumbnailOverlayBadgeViewModel: { thumbnailBadges: [ { thumbnailBadgeViewModel: { text: "1,148 videos" } } ] } } ] } } } },
        metadata: { lockupMetadataViewModel: { title: { content: "Eurodance 90s Party Songs" }, metadata: { contentMetadataViewModel: { metadataRows: [
          { metadataParts: [ { text: { content: "Birra Galassia" } }, { text: { content: "Playlist" } } ] },
          { metadataParts: [ { text: { content: "Around the World · 3:35" } } ] },
          { metadataParts: [ { text: { content: "Be My Lover · 1:03:43" } } ] },
          { metadataParts: [ { text: { content: "View full playlist" } } ] } ] } } } }
      } },
      { lockupViewModel: { contentId: "abcdefghijk", contentType: "LOCKUP_CONTENT_TYPE_VIDEO", metadata: { lockupMetadataViewModel: { title: { content: "a video" } } } } },
      { playlistRenderer: { playlistId: "PLolderlayout123456", title: { simpleText: "Wedding Hits" }, videoCount: "60",
                            shortBylineText: { runs: [ { text: "DJ Old" } ] }, thumbnails: [ { thumbnails: [ { url: "https://i.ytimg.com/vi/x/hq.jpg" } ] } ] } }
    ])

    newer, older = Youtube::Client.parse_playlists_page(html)
    assert_equal({ playlist_id: "PLvZVm5v9C-k_oUkgi2d8I2y3nTL7jrZBx", title: "Eurodance 90s Party Songs", channel: "Birra Galassia", video_count: 1148,
                   thumbnail_url: "https://i.ytimg.com/vi/pSVbF6DGH9U/hq720.jpg", samples: [ "Around the World", "Be My Lover" ] }, newer)
    assert_equal({ playlist_id: "PLolderlayout123456", title: "Wedding Hits", channel: "DJ Old", video_count: 60,
                   thumbnail_url: "https://i.ytimg.com/vi/x/hq.jpg", samples: [] }, older)
    assert_empty Youtube::Client.parse_playlists_page("<html>nothing here</html>")
  end

  test "an unexpected page yields no results instead of an error" do
    assert_empty Youtube::Client.parse_results_page("<html>Before you continue to YouTube</html>")
    assert_empty Youtube::Client.parse_results_page("<script>var ytInitialData = {broken;</script>")
  end

  test "converts the official API's durations" do
    assert_equal "3:51", Youtube::Client.iso_duration("PT3M51S")
    assert_equal "0:45", Youtube::Client.iso_duration("PT45S")
    assert_equal "1:02:03", Youtube::Client.iso_duration("PT1H2M3S")
    assert_nil Youtube::Client.iso_duration("P0D")
  end
end
