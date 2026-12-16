require "application_system_test_case"

# Drives the big screen the way a party does: real YouTube players, a (fake) camera,
# and the host's controls standing in for the timers. Needs an internet connection,
# so it skips itself when YouTube can't be reached.
class StageTest < ApplicationSystemTestCase
  KARAOKE_VIDEO = "5yebPm09eM0" # Queen - Don't Stop Me Now (Karaoke Version), Zoom Karaoke (allows embedding)

  setup do
    @party = parties(:danas)
    @party.update!(playlist_url: "https://www.youtube.com/playlist?list=PLDEoYTx7cT4dC7dkTTYi1exK5iYVtBw0B", voice_enabled: false)
    @performance = sign_up_singer(@party, "Jim", title: "Queen - Don't Stop Me Now (Karaoke Version)", video_id: KARAOKE_VIDEO, note: "Went to Ohio State")
    sign_up_singer(@party, "Ana")
    sign_in users(:one)
  end

  def player_state(name)
    evaluate_script("window.Stimulus.getControllerForElementAndIdentifier(document.getElementById('stage'), 'stage').#{name}?.getPlayerState?.()")
  end

  def wait_until(seconds = 25)
    deadline = Time.current + seconds
    sleep 0.3 until yield || Time.current > deadline
    yield
  end

  def host_clicks(label)
    find(".stage-controls").hover
    click_button label
  end

  # Opens the stage and taps the curtain. Web fonts arriving late nudge the button a few
  # pixels, which can make an automated click miss, so wait for them first.
  def start_the_party
    visit party_stage_path(@party)
    assert_selector ".stage-curtain", text: "Dana's 40th"
    skip "YouTube is unreachable from here" unless wait_until(20) { has_button?("Start the party", wait: 0) }
    evaluate_async_script("const done = arguments[0]; document.fonts.ready.then(() => done(true))")
    yield if block_given?
    click_button "Start the party"
    assert_selector ".stage-curtain.is-open"
  end

  def shot(name)
    page.save_screenshot(Rails.root.join("tmp/screenshots/stage-#{name}.png"))
  end

  test "a full turn on the big screen" do
    # Dance floor: the playlist starts and its video fades in behind the chips.
    start_the_party { shot "0-curtain" }
    loaded_at = evaluate_script("performance.timeOrigin")
    assert wait_until { player_state("background") == 1 }, "background playlist should be playing"
    assert_selector "#bg-layer.is-playing"
    assert_selector ".hud-next", text: "Up next: Jim"
    assert_selector ".hud-qr svg"
    assert find("#now-playing", visible: :all).text(:all).present?, "shows the name of the track that's playing"
    sleep 7 # let the MC's first heckle pop up for the screenshot
    shot "1-dance-floor"

    # Call-up: name in lights, countdown, music still going underneath.
    host_clicks "Call the next singer"
    assert_selector "#stage[data-phase='callup']"
    assert_selector ".callup-name[aria-label='Jim']"
    assert_selector ".callup-song", text: "Queen - Don't Stop Me Now"
    assert_equal 1, player_state("background")
    sleep 3
    shot "2-call-up"

    # Singing: the karaoke video takes over and the dance music is faded out and paused.
    host_clicks "Start the song now"
    assert_selector "#stage[data-phase='singing']"
    assert wait_until { player_state("karaoke") == 1 }, "karaoke video should be playing"
    assert wait_until(8) { player_state("background") == 2 }, "background music should be paused after the fade"
    assert_selector ".camera-pip.is-on"
    assert wait_until(20) { @party.snaps.where(performance: @performance).exists? }, "the camera should take a photo of the singer"
    shot "3-singing"

    # Verdict: karaoke fades out, the music comes back, and the roast lands with the photo.
    host_clicks "End the song"
    assert_selector "#stage[data-phase='roast']"
    assert_selector ".roast-headline", text: @performance.reload.headline
    assert_selector ".roast-photo img"
    assert_selector ".fx"
    assert wait_until { player_state("background") == 1 }, "background music should resume"
    sleep 5
    shot "4-verdict"

    # Scan-to-sing, then back to the dance floor with the next singer on deck.
    host_clicks "Keep it moving"
    assert_selector "#stage[data-phase='interstitial']"
    assert_selector ".qr-title", text: "Scan to pick a song"
    sleep 2
    shot "5-scan-to-sing"

    host_clicks "Keep it moving"
    assert_selector "#stage[data-phase='jukebox']"
    assert_selector ".hud-next", text: "Up next: Ana"
    assert_selector ".ticker-item.from-mc", minimum: 1
    assert_equal 1, player_state("background")
    assert_includes [ -1, 5, 0, nil ], player_state("karaoke"), "karaoke video should be stopped"
    sleep 6 # a polaroid of Jim drops in over the music video
    shot "6-back-to-dance-floor"

    # Every screen change above happened in place. A reload would stop the music and bring the curtain back.
    assert_equal loaded_at, evaluate_script("performance.timeOrigin"), "the stage must never reload itself mid-party"
    assert_selector ".stage-curtain.is-open", visible: :all # still raised, just off-screen
  end

  # Half a second of a 440Hz tone as a WAV file: a stand-in for an ElevenLabs recording that a browser can really play.
  def tone
    samples = Array.new(4000) { |i| (Math.sin(i * 2 * Math::PI * 440 / 8000) * 12_000).round }
    data = samples.pack("s<*")
    "RIFF" + [ 36 + data.bytesize ].pack("V") + "WAVEfmt " + [ 16, 1, 1, 8000, 16_000, 2, 16 ].pack("VvvVVvv") + "data" + [ data.bytesize ].pack("V") + data
  end

  test "the MC's recorded voice plays when a singer is called up" do
    asked_for = []
    Mc::Voice.backend = ->(text) { asked_for << text; tone }
    @party.update!(voice_enabled: true)

    start_the_party
    host_clicks "Call the next singer"
    assert_selector "#stage[data-phase='callup']"

    voice = "window.Stimulus.getControllerForElementAndIdentifier(document.getElementById('stage'), 'stage').voiceAudio"
    assert wait_until(10) { evaluate_script("#{voice}.ended") }, "the recording should play to the end"
    assert_match %r{/stage/voice\?kind=intro}, evaluate_script("#{voice}.currentSrc")
    assert_in_delta 0.5, evaluate_script("#{voice}.duration"), 0.1, "the whole recording was loaded"
    assert_equal [ "Next up: Jim! #{@performance.reload.intro_line}" ], asked_for
    assert_not evaluate_script("window.Stimulus.getControllerForElementAndIdentifier(document.getElementById('stage'), 'stage').talking")
  end

  test "switching playlists mid-party changes the music in place" do
    start_the_party
    assert wait_until { player_state("background") == 1 }, "first playlist should be playing"
    loaded_at = evaluate_script("performance.timeOrigin")
    playing = "window.Stimulus.getControllerForElementAndIdentifier(document.getElementById('stage'), 'stage').background.getVideoUrl()"
    assert_includes evaluate_script(playing), "PLDEoYTx7cT4dC7dkTTYi1exK5iYVtBw0B"

    # The host saves a new playlist from the control room (on any device)...
    @party.update!(playlist_url: "https://www.youtube.com/playlist?list=PLC_T_5B6fsPfjRfi_AcPICITM1TEVWJL9")
    # ...and the stage is told to refresh. Tests have no live connection, so nudge it the way the push would.
    execute_script("Turbo.visit(location.href, { action: 'replace' })")

    assert wait_until { evaluate_script(playing).include?("PLC_T_5B6fsPfjRfi_AcPICITM1TEVWJL9") && player_state("background") == 1 },
           "the new playlist should take over"
    assert_equal loaded_at, evaluate_script("performance.timeOrigin"), "without reloading the stage"
  end

  test "adding a singer from the shared screen" do
    start_the_party

    host_clicks "Add a song"
    within_frame(find("#kiosk iframe")) do
      assert_text "Adding from the big screen"
      click_link "Line-up"
      assert_text "Jim"
    end
    click_button "Done"
    assert_no_selector "dialog[open]"
  end
end
