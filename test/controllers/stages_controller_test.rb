require "test_helper"

class StagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @party = parties(:danas)
    sign_in_as users(:one)
  end

  def stage_value(name)
    css_select("#stage").first["data-stage-#{name}-value"]
  end

  def advance(from, event = "timer")
    post advance_party_stage_path(@party), params: { from: from, event: event }, as: :json
    assert_response :success
    response.parsed_body
  end

  test "the stage needs the host" do
    sign_out
    get party_stage_path(@party)
    assert_redirected_to new_session_path
  end

  test "opening the stage by loopback IP moves to localhost, where YouTube will play music" do
    host! "127.0.0.1:3000"
    get party_stage_path(@party)
    assert_redirected_to "http://localhost:3000/parties/#{@party.id}/stage"
  end

  test "opening the stage by a network IP address explains why karaoke won't play there" do
    host! "192.168.1.87:3000"
    post session_path, params: { email_address: users(:one).email_address, password: "password" }
    get party_stage_path(@party)
    assert_response :success
    assert_select ".stage-curtain .toast-alert", /Open the stage at\s+http:\/\/localhost:3000/
  end

  test "the stage page never asks Turbo to reload it when styles or scripts change" do
    get party_stage_path(@party)
    assert_select "[data-turbo-track]", 0
    assert_select "script[type=importmap]", 1
    assert_select "link[rel=stylesheet]", minimum: 1

    get party_path(@party)
    assert_select "[data-turbo-track=reload]", minimum: 2
  end

  test "an empty dance floor: music settings, QR code, heckling, and nothing to count down to" do
    get party_stage_path(@party)
    assert_response :success
    assert_equal "jukebox", stage_value("phase")
    assert_equal "0", stage_value("duration")
    assert_equal "PLabcdefghij1234567890", stage_value("playlist")
    assert_equal "{}", stage_value("request")
    assert_select "#bg-layer[data-turbo-permanent]"
    assert_select "#karaoke-layer[data-turbo-permanent]"
    assert_select ".hud-qr svg"
    assert_select ".banter p", 5
    assert_select ".hud-next", /The mic is free/
    assert_select ".ticker-item", minimum: 6
    assert_select "meta[name='turbo-refresh-method'][content='morph']"
  end

  test "a guest's jukebox request is handed to the stage to play next" do
    track = @party.jukebox_tracks.create!(guest: @party.guests.named("Ana"), video_id: "bbbbbbbbbbb", title: "Uptown Funk")
    get party_stage_path(@party)
    assert_equal({ "id" => track.id, "videoId" => "bbbbbbbbbbb", "url" => party_jukebox_track_path(@party, track) }, JSON.parse(stage_value("request")))

    patch party_jukebox_track_path(@party, track), params: { status: "playing" }, as: :json
    assert_response :no_content
    assert_equal "playing", track.reload.status
    patch party_jukebox_track_path(@party, track), params: { status: "bogus" }, as: :json
    assert_response :unprocessable_entity
  end

  test "the whole show, screen by screen" do
    sign_up_singer(@party, "Jim", video_id: "kkkkkkkkkkk")
    sign_up_singer(@party, "Ana")

    get party_stage_path(@party)
    assert_equal "45", stage_value("duration")
    assert_select ".hud-next", /Up next: Jim, ABBA - Dancing Queen/
    assert_select ".stage-controls button", "Call the next singer"

    assert_equal({ "moved" => true, "phase" => "callup" }, advance("jukebox"))
    get party_stage_path(@party)
    assert_equal "callup", stage_value("phase")
    assert_equal "kkkkkkkkkkk", stage_value("video")
    assert_equal "25", stage_value("duration")
    assert_match(/Next up: Jim!/, stage_value("say"))
    assert_equal "", stage_value("voice-url"), "no recorded voice unless ElevenLabs is configured"
    assert_select ".callup-name[aria-label=Jim] span", 3
    assert_select ".callup-song", "ABBA - Dancing Queen"
    assert_select ".countdown[style*='--from: 25']"
    assert_select ".fx-spotlights i", 4

    advance("callup", "start_now")
    get party_stage_path(@party)
    assert_equal "singing", stage_value("phase")
    assert_equal "0", stage_value("duration")
    assert_select ".hud-singing", /Jim/
    assert_select ".hud-next", /On deck: Ana/
    assert_select ".screen", 0

    advance("singing", "ended")
    get party_stage_path(@party)
    assert_equal "roast", stage_value("phase")
    performance = @party.reload.current_performance
    assert_select ".roast-who", /Jim just sang ABBA - Dancing Queen/
    assert_select ".roast-headline", performance.headline
    assert_select ".roast-text span", performance.roast.split.size
    assert_select ".roast-chip.award", /#{Regexp.escape(performance.award)}/
    assert_select ".fx.fx-#{performance.effect_name}"
    assert_match performance.roast, stage_value("say")
    assert_select ".ticker-item.from-mc", minimum: 1

    advance("roast")
    get party_stage_path(@party)
    assert_equal "interstitial", stage_value("phase")
    assert_select ".qr-card svg"
    assert_select ".qr-url", /\/p\/funky-llama-42/
    assert_select ".qr-copy", /Up next: Ana/

    advance("interstitial")
    get party_stage_path(@party)
    assert_equal "jukebox", stage_value("phase")
    assert_select ".hud-next", /Up next: Ana/
  end

  test "the verdict screen shows the singer's photo when the camera caught one" do
    performance = sign_up_singer(@party, "Jim")
    put_on_stage(@party)
    post party_snaps_path(@party), params: { media: snap_upload, performance_id: performance.id }
    assert_response :created
    assert_equal performance, @party.snaps.last.performance

    advance("singing", "ended")
    get party_stage_path(@party)
    assert_select ".roast-photo img"
    assert_select ".roast-photo figcaption", "Jim"
    assert_select ".screen-roast.no-photo", 0
  end

  test "with a voice configured the stage is handed a recording of each line, made once and reused" do
    spoken = []
    Mc::Voice.backend = ->(text) { spoken << text; "mp3 bytes for #{text}" }
    performance = sign_up_singer(@party, "Jim")
    advance("jukebox")

    get party_stage_path(@party)
    voice_url = stage_value("voice-url")
    assert_includes voice_url, "kind=intro"

    2.times do
      get voice_url
      assert_response :redirect
    end
    assert_equal [ "Next up: Jim! #{performance.reload.intro_line}" ], spoken
    follow_redirect!
    assert_equal "audio/mpeg", response.media_type
    assert_equal "mp3 bytes for #{spoken.first}", response.body

    advance("callup")
    get party_stage_path(@party)
    assert_equal "", stage_value("voice-url"), "nothing is said over the singer"

    advance("singing", "ended")
    get party_stage_path(@party)
    get stage_value("voice-url")
    assert_equal performance.reload.roast, spoken.last
  end

  test "a party with the voice switched off gets no recordings" do
    Mc::Voice.backend = ->(_text) { flunk "should not be asked to speak" }
    @party.update!(voice_enabled: false)
    sign_up_singer(@party, "Jim")
    advance("jukebox")
    get party_stage_path(@party)
    assert_equal "", stage_value("voice-url")
  end

  test "a failed recording is a 404, which the stage treats as silence" do
    Mc::Voice.backend = ->(_text) { nil }
    performance = sign_up_singer(@party, "Jim")
    advance("jukebox")
    get voice_party_stage_path(@party, performance_id: performance.id, kind: "intro")
    assert_response :not_found
    get voice_party_stage_path(@party, performance_id: performance.id, kind: "../../etc")
    assert_response :not_found
  end

  test "stale requests from the stage are answered but change nothing" do
    sign_up_singer(@party, "Jim")
    advance("jukebox")
    assert_equal({ "moved" => false, "phase" => "callup" }, advance("jukebox"))
  end

  test "photos show up in the stage's slideshow" do
    post party_snaps_path(@party), params: { media: snap_upload }
    get party_stage_path(@party)
    slides = JSON.parse(css_select(".slideshow").first["data-slideshow-items-value"])
    assert_equal 1, slides.size
    assert_equal "photo", slides.first["kind"]
    assert_equal "Dana's 40th", slides.first["caption"]
  end

  test "uploads that aren't photos or clips are refused, and other hosts can't upload at all" do
    post party_snaps_path(@party), params: { media: Rack::Test::UploadedFile.new(StringIO.new("<html>"), "text/html", original_filename: "x.html") }
    assert_response :unprocessable_entity

    sign_out
    sign_in_as users(:two)
    post party_snaps_path(@party), params: { media: snap_upload }
    assert_response :not_found
    assert_empty @party.snaps
  end
end
