require "test_helper"

class McJobsTest < ActiveJob::TestCase
  setup do
    @party = parties(:danas)
    @performance = sign_up_singer(@party, "Jim")
  end

  test "jobs do nothing when no AI is configured" do
    GenerateIntroJob.perform_now(@performance)
    GenerateBanterJob.perform_now(@party)
    assert_nil @performance.reload.intro_line
    assert_nil @party.reload.banter
  end

  test "the intro job stores the MC's introduction" do
    Mc::Brain.backend = ->(**) { { intro: "Jim, your moment has come." } }
    GenerateIntroJob.perform_now(@performance)
    assert_equal "Jim, your moment has come.", @performance.reload.intro_line
  end

  test "with a voice configured, lines are recorded as soon as they are written" do
    Mc::Brain.backend = ->(**) { { intro: "Jim, your moment has come.", headline: "Bold", roast: "A custom burn for Jim." } }
    spoken = []
    Mc::Voice.backend = ->(text) { spoken << text; "mp3" }

    GenerateIntroJob.perform_now(@performance)
    assert @performance.reload.intro_voice.attached?
    put_on_stage(@party)
    GenerateVerdictJob.perform_now(@performance.reload)
    assert @performance.reload.verdict_voice.attached?
    assert_equal [ "Next up: Jim! Jim, your moment has come.", "A custom burn for Jim." ], spoken
  end

  test "the verdict job writes a verdict while the singer is on stage" do
    Mc::Brain.backend = ->(**) { { headline: "Bold", roast: "A custom burn for Jim." } }
    put_on_stage(@party)
    GenerateVerdictJob.perform_now(@performance.reload)
    assert_equal "A custom burn for Jim.", @performance.reload.roast
  end

  test "a verdict that arrives after the song is over doesn't overwrite the one already on screen" do
    Mc::Brain.backend = ->(**) { { headline: "Late", roast: "Too late." } }
    put_on_stage(@party)
    @party.advance!(from: "singing")
    shown = @performance.reload.roast
    GenerateVerdictJob.perform_now(@performance)
    assert_equal "done", @performance.status
    assert_equal shown, @performance.reload.roast
  end

  test "the photo is only shared with the AI when the host turned that on" do
    images = []
    Mc::Brain.backend = ->(**request) { images << request[:image]; { headline: "x", roast: "y" } }
    put_on_stage(@party)
    @party.snaps.create!(media: snap_upload, performance: @performance)

    GenerateVerdictJob.perform_now(@performance.reload)
    assert_nil images.last

    @performance.update!(verdict: nil)
    @party.update!(photo_roasts: true)
    GenerateVerdictJob.perform_now(Performance.find(@performance.id))
    assert images.last.present?, "passes a local file path for the latest photo"
  end

  test "the banter job stores fresh lines for the dance floor" do
    Mc::Brain.backend = ->(**) { { lines: %w[a b c d e] } }
    GenerateBanterJob.perform_now(@party)
    assert_equal %w[a b c d e], @party.reload.banter
  end
end
