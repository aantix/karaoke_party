require "test_helper"

class PartiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @party = parties(:danas)
    sign_in_as users(:one)
  end

  test "hosting requires signing in" do
    sign_out
    get parties_path
    assert_redirected_to new_session_path
  end

  test "a host sees only their own parties" do
    get parties_path
    assert_response :success
    assert_select "h2", "Dana's 40th"
    assert_select "h2", text: "Mike's garage night", count: 0
  end

  test "a host can't open, change or delete someone else's party" do
    other = parties(:mikes)
    get party_path(other)
    assert_response :not_found
    patch party_path(other), params: { party: { name: "Hijacked" } }
    assert_response :not_found
    delete party_path(other)
    assert_response :not_found
    get party_stage_path(other)
    assert_response :not_found
    assert_equal "Mike's garage night", other.reload.name
  end

  test "a host can run many parties" do
    assert_difference -> { users(:one).parties.count }, 1 do
      post parties_path, params: { party: { name: "New Year's Eve", vibe: "Sequins", roast_level: "savage", break_seconds: 180,
                                            playlist_url: "https://www.youtube.com/playlist?list=PLnewyearseve12345" } }
    end
    party = users(:one).parties.order(:id).last
    assert_redirected_to party_path(party)
    assert_equal "savage", party.roast_level
    assert_equal 180, party.break_seconds
  end

  test "a bad playlist link is caught when saving" do
    post parties_path, params: { party: { name: "Oops", playlist_url: "https://example.com/not-youtube" } }
    assert_response :unprocessable_entity
    assert_select ".toast-alert li", /YouTube playlist link/
  end

  test "the host can search for a playlist and start playing it" do
    Youtube::Search.client_override = youtube = FakeYoutubeClient.new(playlists: [
      playlist("PLaaaaaaaaaaaaaaaa", title: "90s Dance Party"),
      playlist("PLabcdefghij1234567890", title: "The one already playing")
    ])

    get party_path(@party, playlist_q: "90s dance party")
    assert_response :success
    assert_equal [ "90s dance party" ], youtube.searches
    assert_select "#playlist li", 2
    assert_select "#playlist li:first-child", /90s Dance Party.*94 videos by DJ Dizzee.*Starts with Believe and Barbie Girl/m
    assert_select "#playlist li:first-child form[action=?] input[name='party[playlist_url]'][value=?]", party_path(@party), "https://www.youtube.com/playlist?list=PLaaaaaaaaaaaaaaaa"
    assert_select "#playlist li:last-child .tag", "Playing now"
    assert_select "#playlist li:last-child form", 0

    patch party_path(@party), params: { party: { playlist_url: "https://www.youtube.com/playlist?list=PLaaaaaaaaaaaaaaaa" } }
    assert_redirected_to party_path(@party)
    assert_equal "PLaaaaaaaaaaaaaaaa", @party.reload.playlist_id
  end

  test "a playlist search with no results says so, and the control room doesn't search unless asked" do
    Youtube::Search.client_override = youtube = FakeYoutubeClient.new(playlists: [])
    get party_path(@party)
    assert_empty youtube.searches
    assert_select "#playlist li", 0

    get party_path(@party, playlist_q: "zzzz")
    assert_select "#playlist p", /No playlists turned up for "zzzz"/
  end

  test "the control room switches playlists in one step" do
    get party_path(@party)
    assert_select "form[action=?] input[name='party[playlist_url]']", party_path(@party)
    assert_select "a[href=?]", "https://www.youtube.com/playlist?list=PLabcdefghij1234567890"

    patch party_path(@party), params: { party: { playlist_url: "https://www.youtube.com/watch?v=abcdefghijk&list=PLnewplaylist1234567" } }
    assert_redirected_to party_path(@party)
    follow_redirect!
    assert_select ".toast", /Playlist switched/
    assert_equal "PLnewplaylist1234567", @party.reload.playlist_id

    get party_stage_path(@party)
    assert_equal "PLnewplaylist1234567", css_select("#stage").first["data-stage-playlist-value"]
  end

  test "a party has a location and the host's answer about social media posting" do
    get edit_party_path(@party)
    assert_select "input[name='party[location]']"
    assert_select "input[type=checkbox][name='party[social_networks][]']", 4
    assert_select "legend", /Can we post highlights from this party on social media\?/

    patch party_path(@party), params: { party: { location: "  Dana's basement,  Columbus ", social_networks: [ "", "instagram", "tiktok", "myspace" ] } }
    assert_redirected_to party_path(@party)
    @party.reload
    assert_equal "Dana's basement, Columbus", @party.location
    assert_equal %w[instagram tiktok], @party.social_networks
    assert @party.shareable_on?(:tiktok)
    assert_not @party.shareable_on?(:x)

    follow_redirect!
    assert_select "p", /Dana's basement, Columbus\. Highlights can be posted on Instagram and TikTok\./
    get edit_party_path(@party)
    assert_select "input[type=checkbox][name='party[social_networks][]'][checked]", 2

    patch party_path(@party), params: { party: { social_networks: [ "" ] } }
    assert_empty @party.reload.social_networks
    follow_redirect!
    assert_select "p", /Nothing from this party is posted on social media/
  end

  test "the host chooses whether the photo album is public or private" do
    get party_path(@party)
    assert_select "p", /Anyone with the party link can see the photo album/
    get edit_party_path(@party)
    assert_select "input[type=checkbox][name='party[album_private]']:not([checked])"

    patch party_path(@party), params: { party: { album_private: "1" } }
    assert @party.reload.album_private?
    follow_redirect!
    assert_select "p", /The photo album is private/

    patch party_path(@party), params: { party: { album_private: "0" } }
    assert_not @party.reload.album_private?
  end

  test "roasting can be switched off" do
    patch party_path(@party), params: { party: { roasts_enabled: "0", voice_enabled: "0" } }
    assert_redirected_to party_path(@party)
    assert_not @party.reload.roasts_enabled?
    assert_not @party.voice_enabled?
  end

  test "the control room shows the invite code, the line, requests and messages, with controls" do
    jim = sign_up_singer(@party, "Jim", note: "Go Buckeyes")
    ana = sign_up_singer(@party, "Ana")
    @party.jukebox_tracks.create!(guest: ana.guest, video_id: "bbbbbbbbbbb", title: "Uptown Funk")
    @party.shouts.create!(guest: jim.guest, body: "Ana is flat")

    get party_path(@party)
    assert_response :success
    assert_select "[aria-label*=?] svg", "/p/funky-llama-42"
    assert_select "ol li", 2
    assert_select "ol li:first-child", /Jim.*Go Buckeyes/m
    assert_select "form[action=?]", party_performance_path(@party, ana), minimum: 1
    assert_select "li", /Uptown Funk/
    assert_select "li", /Jim:.*Ana is flat/m
    assert_select "turbo-cable-stream-source"
  end

  test "moving a singer to the front and removing a singer" do
    jim = sign_up_singer(@party, "Jim")
    ana = sign_up_singer(@party, "Ana")

    patch party_performance_path(@party, ana)
    assert_redirected_to party_path(@party)
    assert_equal ana, @party.next_performance

    delete party_performance_path(@party, ana)
    assert_equal [ jim ], @party.queue.to_a
  end

  test "removing a jukebox request and a banner message" do
    guest = @party.guests.named("Ana")
    track = @party.jukebox_tracks.create!(guest: guest, video_id: "bbbbbbbbbbb", title: "Uptown Funk")
    shout = @party.shouts.create!(guest: guest, body: "Too far")

    delete party_jukebox_track_path(@party, track)
    delete party_shout_path(@party, shout)
    assert_empty @party.jukebox_tracks.reload
    assert_empty @party.shouts.reload
  end

  test "deleting a party takes its line-up and photos with it" do
    sign_up_singer(@party, "Jim")
    @party.snaps.create!(media: snap_upload)
    assert_difference [ -> { Party.count }, -> { Snap.count }, -> { Performance.count } ], -1 do
      delete party_path(@party)
    end
    assert_redirected_to parties_path
  end
end
