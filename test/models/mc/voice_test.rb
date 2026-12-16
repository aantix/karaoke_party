require "test_helper"

class Mc::VoiceTest < ActiveSupport::TestCase
  setup do
    @performance = sign_up_singer(parties(:danas), "Jim")
    @performance.update!(intro_line: "Jim has something to prove.")
    @spoken = []
  end

  def voice_says(reply = "mp3 bytes")
    Mc::Voice.backend = ->(text) { @spoken << text; reply }
  end

  test "with no ElevenLabs key there is no recording, and the stage falls back to the browser's voice" do
    assert_not Mc::Voice.enabled?
    assert_nil Mc::Voice.speak("Hello room")
    assert_nil @performance.voice_for("intro")
  end

  test "a line is recorded once and reused" do
    voice_says
    first = @performance.voice_for("intro")
    assert first.attached?
    assert_equal "audio/mpeg", first.content_type
    assert_equal "mp3 bytes", first.download

    @performance.reload.voice_for("intro")
    assert_equal [ "Next up: Jim! Jim has something to prove." ], @spoken
  end

  test "rewriting the line makes a fresh recording" do
    voice_says
    @performance.voice_for("intro")
    @performance.update!(intro_line: "Jim, round two.")
    @performance.voice_for("intro")
    assert_equal 2, @spoken.size
    assert_equal "Next up: Jim! Jim, round two.", @spoken.last
  end

  test "the verdict recording is just the verdict line" do
    voice_says
    @performance.update!(verdict: { "headline" => "Stay in there", "roast" => "Jim, lock the door next time.", "award" => "Wasted Rehearsal" })
    @performance.voice_for("verdict")
    assert_equal [ "Jim, lock the door next time." ], @spoken
  end

  test "nothing to say, an unknown kind, or a failed call all mean no recording" do
    voice_says
    assert_nil @performance.voice_for("verdict"), "no verdict written yet"
    assert_nil @performance.voice_for("anything-else")
    voice_says(nil)
    assert_nil @performance.voice_for("intro")
    assert_not @performance.intro_voice.attached?
    Mc::Voice.backend = ->(_text) { raise "ElevenLabs is down" }
    assert_nil Mc::Voice.speak("Hello")
  end
end
