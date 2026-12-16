require "test_helper"

class Youtube::SearchTest < ActiveSupport::TestCase
  test "karaoke searches add the word karaoke; jukebox searches don't" do
    assert_equal "dancing queen karaoke", Youtube::Search.new("  dancing   queen ", client: FakeYoutubeClient.new).terms
    assert_equal "Dancing Queen karaoke", Youtube::Search.new("Dancing Queen karaoke", client: FakeYoutubeClient.new).terms
    assert_equal "uptown funk", Youtube::Search.new("uptown funk", kind: "jukebox", client: FakeYoutubeClient.new).terms
  end

  test "Sound Choice and Sunfly versions go first, then known karaoke labels, then the rest" do
    client = FakeYoutubeClient.new([
      video("aaaaaaaaaaa", title: "Dancing Queen karaoke", channel: "Random Uploader"),
      video("bbbbbbbbbbb", title: "ABBA - Dancing Queen (Karaoke Version)", channel: "Sing King"),
      video("ccccccccccc", title: "ABBA - Dancing Queen", channel: "Sunfly Karaoke Retro"),
      video("ddddddddddd", title: "Dancing Queen - Abba [SC Karaoke]", channel: "KaraokeFan88"),
      video("eeeeeeeeeee", title: "ABBA - Dancing Queen (Official Music Video)", channel: "ABBA")
    ])
    results = Youtube::Search.new("dancing queen", client: client).results

    assert_equal %w[ccccccccccc ddddddddddd bbbbbbbbbbb aaaaaaaaaaa eeeeeeeeeee], results.map(&:video_id)
    assert_equal [ true, true, false, false, false ], results.map(&:preferred)
  end

  test "the letters SC inside ordinary words don't count as Sound Choice" do
    client = FakeYoutubeClient.new([ video("aaaaaaaaaaa", title: "Scorpions - Wind of Change (Karaoke)", channel: "Disco Karaoke") ])
    assert_not Youtube::Search.new("wind of change", client: client).results.first.preferred
  end

  test "goes looking for pro-label versions and keeps only ones for the requested song" do
    client = FakeYoutubeClient.new(->(terms) {
      case terms
      when /sunfly/ then [ video("sssssssssss", title: "ABBA - Dancing Queen", channel: "Sunfly Karaoke"),
                           video("ttttttttttt", title: "ABBA - Mamma Mia", channel: "Sunfly Karaoke") ]
      when /sound choice/ then []
      else [ video("mmmmmmmmmmm") ]
      end
    })
    results = Youtube::Search.new("dancing queen", client: client).results

    assert_equal [ "dancing queen karaoke", "dancing queen karaoke sound choice", "dancing queen karaoke sunfly" ], client.searches.sort
    assert_equal %w[sssssssssss mmmmmmmmmmm], results.map(&:video_id)
  end

  test "drops preview clips, compilations, live streams, audio-only tracks and duplicates" do
    client = FakeYoutubeClient.new([
      video("aaaaaaaaaaa", duration: "0:56"),
      video("bbbbbbbbbbb", duration: "1:02:10"),
      video("ccccccccccc", duration: nil),
      video("ddddddddddd", channel: "Sunfly House Band - Topic"),
      video("eeeeeeeeeee"),
      video("eeeeeeeeeee")
    ])
    assert_equal %w[eeeeeeeeeee], Youtube::Search.new("dancing queen", client: client).results.map(&:video_id)
  end

  test "videos that can't be played inside another website are left out" do
    client = FakeYoutubeClient.new([ video("aaaaaaaaaaa", channel: "Sing King"), video("bbbbbbbbbbb", channel: "Zoom Karaoke") ], blocked: [ "aaaaaaaaaaa" ])
    assert_equal %w[bbbbbbbbbbb], Youtube::Search.new("dancing queen", client: client).results.map(&:video_id)
    assert_equal %w[bbbbbbbbbbb], Youtube::Search.new("dancing queen", kind: "jukebox", client: client).results.map(&:video_id)
  end

  test "jukebox searches keep YouTube's own order and never mark tracks as pro karaoke" do
    client = FakeYoutubeClient.new([ video("aaaaaaaaaaa", title: "Uptown Funk (Official Video)"), video("bbbbbbbbbbb", title: "Uptown Funk karaoke SC") ])
    results = Youtube::Search.new("uptown funk", kind: "jukebox", client: client).results
    assert_equal %w[aaaaaaaaaaa bbbbbbbbbbb], results.map(&:video_id)
    assert results.none?(&:preferred)
    assert_equal [ "uptown funk" ], client.searches
  end

  test "repeat searches are answered from the cache; empty results are not cached" do
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    client = FakeYoutubeClient.new([ video ])
    2.times { assert_equal 1, Youtube::Search.new("Dancing Queen", client: client).results.size }
    assert_equal 1, Youtube::Search.new("dancing queen", client: client).results.size
    assert_equal 3, client.searches.size, "one search (three lookups), not three"

    empty = FakeYoutubeClient.new([])
    2.times { Youtube::Search.new("zzzz", client: empty).results }
    assert_equal 6, empty.searches.size
  ensure
    Rails.cache = original
  end

  test "a blank search does nothing" do
    client = FakeYoutubeClient.new([ video ])
    assert_empty Youtube::Search.new("   ", client: client).results
    assert_empty client.searches
  end
end
