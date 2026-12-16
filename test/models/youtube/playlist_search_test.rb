require "test_helper"

class Youtube::PlaylistSearchTest < ActiveSupport::TestCase
  test "returns playlists ready to hand to the stage" do
    client = FakeYoutubeClient.new(playlists: [ playlist ])
    result = Youtube::PlaylistSearch.new("  90s   dance party ", client: client).results.first

    assert_equal [ "90s dance party" ], client.searches
    assert_equal "90s Dance Party", result.title
    assert_equal 94, result.video_count
    assert_equal "https://www.youtube.com/playlist?list=PLaaaaaaaaaaaaaaaa", result.url
    assert parties(:danas).tap { |party| party.playlist_url = result.url }.valid?, "the link is one a party accepts"
  end

  test "leaves out mixes, tiny playlists, duplicates and playlists that are private or gone" do
    client = FakeYoutubeClient.new(blocked: [ "PLprivate123456789" ], playlists: [
      playlist("RDabcdefghijk12345", title: "Mix"),
      playlist("PLtiny1234567890ab", title: "Three songs", video_count: 3),
      playlist("PLprivate123456789", title: "Went private"),
      playlist("PLgood12345678901a", title: "Good one"),
      playlist("PLgood12345678901a", title: "Good one again"),
      playlist("PLunknowncount1234", title: "No count shown", video_count: nil)
    ])
    assert_equal %w[PLgood12345678901a PLunknowncount1234], Youtube::PlaylistSearch.new("party", client: client).results.map(&:playlist_id)
  end

  test "shows at most eight" do
    client = FakeYoutubeClient.new(playlists: Array.new(15) { |i| playlist("PLlist#{i.to_s.rjust(12, '0')}") })
    assert_equal 8, Youtube::PlaylistSearch.new("party", client: client).results.size
  end

  test "repeat searches come from the cache, and a blank search does nothing" do
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    client = FakeYoutubeClient.new(playlists: [ playlist ])
    2.times { assert_equal 1, Youtube::PlaylistSearch.new("90s Dance", client: client).results.size }
    assert_equal 1, client.searches.size
    assert_empty Youtube::PlaylistSearch.new("  ", client: client).results
    assert_equal 1, client.searches.size
  ensure
    Rails.cache = original
  end
end
