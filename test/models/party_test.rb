require "test_helper"

class PartyTest < ActiveSupport::TestCase
  setup { @party = parties(:danas) }

  test "new parties get a memorable, unique code" do
    party = users(:one).parties.create!(name: "Round two")
    assert_match(/\A[a-z]+-[a-z]+-\d{2}\z/, party.code)
    assert_not_equal @party.code, party.code
  end

  test "reads the playlist id out of any YouTube link that has one" do
    assert_equal "PLabcdefghij1234567890", @party.playlist_id
    @party.playlist_url = "https://www.youtube.com/watch?v=abcdefghijk&list=PLzzzzzzzzzz99&index=2"
    assert_equal "PLzzzzzzzzzz99", @party.playlist_id
    @party.playlist_url = "PLbareplaylistid12345"
    assert_equal "PLbareplaylistid12345", @party.playlist_id
  end

  test "rejects a playlist link that isn't a playlist" do
    @party.playlist_url = "https://www.youtube.com/watch?v=abcdefghijk"
    assert_not @party.valid?
    assert_match(/playlist link/, @party.errors[:playlist_url].first)
    @party.playlist_url = ""
    assert @party.valid?
  end

  test "the dance floor waits for a singer, then counts down the host's chosen break" do
    assert_equal 0, @party.auto_advance_seconds
    sign_up_singer(@party, "Jim")
    assert_equal 45, @party.auto_advance_seconds
  end

  test "a full turn: call up, sing, verdict, scan-to-sing, back to the dance floor" do
    performance = sign_up_singer(@party, "Jim")

    assert @party.advance!(from: "jukebox")
    assert_equal "callup", @party.phase
    assert_equal performance, @party.current_performance
    assert_equal "called", performance.reload.status
    assert performance.intro_line.present?, "falls back to a stock intro when the AI hasn't written one"
    assert_includes @party.say_text, "Next up: Jim!"

    assert @party.advance!(from: "callup")
    assert_equal "singing", @party.phase
    assert_equal "singing", performance.reload.status
    assert_equal 0, @party.auto_advance_seconds, "the song itself decides when singing ends"

    assert @party.advance!(from: "singing", event: "ended")
    assert_equal "roast", @party.phase
    performance.reload
    assert_equal "done", performance.status
    assert performance.roast.present?
    assert_equal performance.roast, @party.say_text, "the MC says the verdict line and nothing else"

    assert @party.advance!(from: "roast")
    assert_equal "interstitial", @party.phase

    assert @party.advance!(from: "interstitial")
    assert_equal "jukebox", @party.phase
    assert_nil @party.current_performance
    assert_equal 5, @party.phase_seq
  end

  test "a late or repeated request from the stage can't skip a step" do
    sign_up_singer(@party, "Jim")
    assert @party.advance!(from: "jukebox")
    assert_not @party.advance!(from: "jukebox"), "second timer firing for the old phase is ignored"
    assert_equal "callup", @party.phase
    assert_not @party.advance!(from: "roast")
    assert_equal 1, @party.phase_seq
  end

  test "the dance floor stays put when nobody is waiting" do
    assert_not @party.advance!(from: "jukebox")
    assert_equal "jukebox", @party.phase
  end

  test "skipping a no-show sends the party back to the music without a verdict" do
    performance = sign_up_singer(@party, "Jim")
    @party.advance!(from: "jukebox")
    assert @party.advance!(from: "callup", event: "skip")
    assert_equal "jukebox", @party.phase
    assert_equal "skipped", performance.reload.status
    assert_nil performance.verdict
  end

  test "a karaoke video that won't play drops the singer and tells the room" do
    performance = sign_up_singer(@party, "Jim")
    put_on_stage(@party)
    assert_difference -> { @party.shouts.where(source: "mc").count }, 1 do
      assert @party.advance!(from: "singing", event: "failed")
    end
    assert_equal "jukebox", @party.phase
    assert_equal "skipped", performance.reload.status
    assert_match(/Jim/, @party.shouts.recent.first.body)
  end

  test "starting a song asks the MC for a verdict, and returning to the dance floor asks for fresh banter" do
    sign_up_singer(@party, "Jim")
    @party.advance!(from: "jukebox")
    assert_enqueued_with(job: GenerateVerdictJob) { @party.advance!(from: "callup") }
    @party.advance!(from: "singing")
    @party.advance!(from: "roast")
    assert_enqueued_with(job: GenerateBanterJob) { @party.advance!(from: "interstitial") }
  end

  test "banter always has five lines, padding AI lines with the joke book" do
    assert_equal 5, @party.banter_lines.size
    @party.banter = [ "Only one custom line" ]
    lines = @party.banter_lines
    assert_equal 5, lines.size
    assert_equal "Only one custom line", lines.first
    assert_equal lines, @party.banter_lines, "stable between refreshes so on-screen animations aren't disturbed"
  end

  test "every change inside a party refreshes the screens watching it" do
    assert_enqueued_with(job: Turbo::Streams::BroadcastStreamJob) do
      @party.shouts.create!(source: "guest", guest: @party.guests.named("Ana"), body: "Hello room")
    end
  end
end
