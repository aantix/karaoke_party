require "test_helper"

class CrowdFlowTest < ActionDispatch::IntegrationTest
  setup do
    @party = parties(:danas)
    Youtube::Search.client_override = @youtube = FakeYoutubeClient.new([
      video("sssssssssss", title: "ABBA - Dancing Queen", channel: "Sunfly Karaoke"),
      video("kkkkkkkkkkk", title: "ABBA - Dancing Queen (Karaoke Version)", channel: "Sing King")
    ])
  end

  def join_as(name)
    post crowd_guest_path(code: @party.code), params: { name: name }
    follow_redirect!
  end

  def song(id = "sssssssssss", title = "ABBA - Dancing Queen")
    { video_id: id, title: title, channel: "Sunfly Karaoke", duration: "3:53", thumbnail_url: "https://i.ytimg.com/vi/#{id}/mqdefault.jpg" }
  end

  test "a party link that doesn't exist is a 404" do
    get crowd_root_path(code: "no-such-party")
    assert_response :not_found
  end

  test "a new guest is asked for their name, with no account needed" do
    get crowd_root_path(code: @party.code)
    assert_response :success
    assert_select "h1", /Dana's 40th/
    assert_select "form[action=?] input[name=name]", crowd_guest_path(code: @party.code)

    assert_difference -> { @party.guests.count }, 1 do
      join_as "Jim"
    end
    assert_select "p", /Singing as Jim/
    assert_select "h1", "What are you singing?"
    assert_select ".tabbar-item", 4
    assert_select ".tabbar-item.is-current", /Sing/
  end

  test "guests are told up front when the host has allowed social media posting" do
    get crowd_root_path(code: @party.code)
    assert_select "p", text: /can be posted on/, count: 0

    @party.update!(social_networks: %w[x facebook])
    get crowd_root_path(code: @party.code)
    assert_select "p", /photos and clips from tonight can be posted on X and Facebook/
  end

  test "a blank name is sent back with an explanation" do
    post crowd_guest_path(code: @party.code), params: { name: "  " }
    follow_redirect!
    assert_select ".toast-alert", /We need a name/
  end

  test "searching finds karaoke versions and flags the pro labels" do
    join_as "Jim"
    get crowd_root_path(code: @party.code, tab: "sing", q: "dancing queen")
    assert_response :success
    assert_includes @youtube.searches, "dancing queen karaoke"
    assert_select "details.result", 2
    assert_select "details.result:first-of-type", /Sunfly Karaoke.*Pro karaoke track/m
    assert_select "details.result:first-of-type input[name='video[video_id]'][value=sssssssssss]"
    assert_select "details.result textarea[name=note]", 2
    assert_select "[data-turbo-permanent][id^=results-]"
  end

  test "a search with no results says what to try" do
    Youtube::Search.client_override = FakeYoutubeClient.new([])
    join_as "Jim"
    get crowd_root_path(code: @party.code, tab: "sing", q: "qwertyuiop")
    assert_select ".sticker", /Nothing turned up for "qwertyuiop"/
  end

  test "getting in line with a note for the MC" do
    join_as "Jim"
    assert_difference -> { @party.performances.count }, 1 do
      post crowd_performances_path(code: @party.code), params: { video: song, note: "Go Buckeyes" }
    end
    assert_redirected_to crowd_root_path(code: @party.code, tab: "lineup")
    follow_redirect!
    assert_select ".toast", /You're in line at number 1/
    assert_select ".slip.is-mine", /Jim \(that's you\).*ABBA - Dancing Queen/m

    performance = @party.performances.last
    assert_equal "Go Buckeyes", performance.note
    assert_equal "Jim", performance.singer_name
    assert_equal "sssssssssss", performance.video_id
  end

  test "the third song in a row is turned away politely" do
    join_as "Jim"
    2.times { |i| post crowd_performances_path(code: @party.code), params: { video: song("aaaaaaaaaa#{i}", "Song #{i}") } }
    assert_no_difference -> { @party.performances.count } do
      post crowd_performances_path(code: @party.code), params: { video: song("ccccccccccc", "Greedy") }
    end
    follow_redirect!
    assert_select ".toast-alert", /already have 2 songs waiting/
  end

  test "guests can back out of their own song but not someone else's" do
    anas = sign_up_singer(@party, "Ana")
    join_as "Jim"
    post crowd_performances_path(code: @party.code), params: { video: song }
    mine = @party.performances.order(:id).last

    delete crowd_performance_path(anas, code: @party.code)
    assert Performance.exists?(anas.id)
    delete crowd_performance_path(mine, code: @party.code)
    assert_not Performance.exists?(mine.id)
  end

  test "nothing can be requested without joining first" do
    assert_no_difference [ -> { Performance.count }, -> { JukeboxTrack.count }, -> { Shout.count } ] do
      post crowd_performances_path(code: @party.code), params: { video: song }
      post crowd_jukebox_tracks_path(code: @party.code), params: { video: song }
      post crowd_shouts_path(code: @party.code), params: { body: "hi" }
    end
    assert_redirected_to crowd_root_path(code: @party.code)
  end

  test "requesting a dance floor track searches without the word karaoke" do
    join_as "Ana"
    get crowd_root_path(code: @party.code, tab: "jukebox", q: "uptown funk")
    assert_equal [ "uptown funk" ], @youtube.searches
    assert_select "h1", "What should we dance to?"
    assert_select "details.result textarea[name=note]", 0

    assert_difference -> { @party.jukebox_tracks.count }, 1 do
      post crowd_jukebox_tracks_path(code: @party.code), params: { video: song("fffffffffff", "Uptown Funk") }
    end
    follow_redirect!
    assert_select ".toast", /Added to the jukebox/
    assert_select "li", /Uptown Funk.*Picked by Ana/m
  end

  test "posting a message for the scrolling banner" do
    join_as "Ana"
    get crowd_root_path(code: @party.code, tab: "shout")
    assert_select "textarea[name=body][maxlength='140']"

    post crowd_shouts_path(code: @party.code), params: { body: "Mike, we heard you practicing" }
    follow_redirect!
    assert_select ".toast", /Watch the bottom of the big screen/
    assert_select "li", /Ana:.*Mike, we heard you practicing/m

    post crowd_shouts_path(code: @party.code), params: { body: "x" * 200 }
    follow_redirect!
    assert_select ".toast-alert", /1 to 140 characters/
    assert_equal 1, @party.shouts.count
  end

  test "guests see who is on stage" do
    sign_up_singer(@party, "Zed")
    put_on_stage(@party)
    join_as "Ana"
    assert_select "p", /On stage now:\s+Zed/
  end

  test "the shared screen can add songs for anyone by name, without a cookie" do
    get crowd_root_path(code: @party.code, kiosk: 1, tab: "sing", q: "dancing queen")
    assert_response :success
    assert_select "p", /Adding from the big screen/
    assert_select "details.result input[name=singer_name]", 2
    assert_select "form[method=get] input[name=kiosk]"
    assert_select "a.tabbar-item[href*='kiosk=1']", 4

    post crowd_performances_path(code: @party.code, kiosk: 1), params: { video: song, singer_name: "Grandma Jo", note: "First time" }
    assert_redirected_to crowd_root_path(code: @party.code, tab: "lineup", kiosk: 1)
    follow_redirect!
    assert_select ".toast", /Grandma Jo is in line at number 1/
    assert_equal "Grandma Jo", @party.performances.last.singer_name

    post crowd_performances_path(code: @party.code, kiosk: 1), params: { video: song, singer_name: "" }
    follow_redirect!
    assert_select ".toast-alert", /Add a name/
  end

  test "identity doesn't leak between parties" do
    join_as "Jim"
    get crowd_root_path(code: parties(:mikes).code)
    assert_select "form[action=?]", crowd_guest_path(code: parties(:mikes).code)
  end

  test "the album collects each performance with its verdict and photos" do
    performance = sign_up_singer(@party, "Jim")
    put_on_stage(@party)
    @party.snaps.create!(media: snap_upload, performance: performance)
    @party.snaps.create!(media: snap_upload)
    @party.advance!(from: "singing")

    get crowd_album_path(code: @party.code)
    assert_response :success
    assert_select "h2", "Jim sang ABBA - Dancing Queen"
    assert_select "p", /#{Regexp.escape(performance.reload.roast)}/
    assert_select ".tag", /#{Regexp.escape(performance.award)}/
    assert_select "figure.polaroid img", 2
    assert_select "h2", "Around the room"
  end

  test "the album is public by default: anyone with the link can look, joined or not" do
    @party.snaps.create!(media: snap_upload)
    get crowd_album_path(code: @party.code)
    assert_response :success
    assert_select "figure.polaroid img", 1

    join_as "Ana"
    assert_select "a[href=?]", crowd_album_path(code: @party.code), text: "Photos"
  end

  test "a host can lock the album so only they can see it" do
    @party.update!(album_private: true)
    @party.snaps.create!(media: snap_upload)

    get crowd_album_path(code: @party.code)
    assert_response :forbidden
    assert_select "h1", "This album is private"
    assert_select "figure.polaroid", 0

    join_as "Ana"
    assert_select "a", text: "Photos", count: 0
    get crowd_album_path(code: @party.code)
    assert_response :forbidden

    sign_in_as users(:two) # a different host is still a stranger here
    get crowd_album_path(code: @party.code)
    assert_response :forbidden

    sign_in_as users(:one)
    get crowd_album_path(code: @party.code)
    assert_response :success
    assert_select "figure.polaroid img", 1
    assert_select "p", /private: only you can see this/
  end

  test "an empty album invites people back later" do
    get crowd_album_path(code: @party.code)
    assert_select "h2", "No evidence yet"
  end
end
