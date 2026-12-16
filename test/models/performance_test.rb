require "test_helper"

class PerformanceTest < ActiveSupport::TestCase
  setup { @party = parties(:danas) }

  test "cleans a YouTube karaoke title down to the song" do
    {
      "ABBA - Dancing Queen (Karaoke Version)" => "ABBA - Dancing Queen",
      "Dancing Queen - ABBA | Karaoke Version | KaraFun" => "Dancing Queen - ABBA",
      "Neil Diamond - Sweet Caroline (Karaoke Version) with Lyrics On Screen" => "Neil Diamond - Sweet Caroline On Screen",
      "Mr. Brightside [HD Karaoke] - The Killers" => "Mr. Brightside - The Killers",
      "Karaoke" => "Karaoke"
    }.each do |title, expected|
      assert_equal expected, Performance.new(title: title).song_name
    end
  end

  test "the line rotates: first-timers sing before anyone gets a second turn" do
    jim_first = sign_up_singer(@party, "Jim")
    jim_second = sign_up_singer(@party, "Jim", title: "Second song")
    ana_first = sign_up_singer(@party, "Ana")

    assert_equal [ jim_first, ana_first, jim_second ], @party.queue.to_a
    assert_equal 2, ana_first.position_in_line
  end

  test "the host can move a singer to the front" do
    sign_up_singer(@party, "Jim")
    ana = sign_up_singer(@party, "Ana")
    ana.bump!
    assert_equal ana, @party.next_performance
  end

  test "a guest can only hold two spots in line at once" do
    2.times { |i| sign_up_singer(@party, "Jim", title: "Song #{i}") }
    third = @party.performances.new(guest: @party.guests.named("Jim"), video_id: "abcdefghijk", title: "One too many")
    assert_not third.valid?
    assert_match(/already have 2 songs waiting/, third.errors.full_messages.first)
  end

  test "rejects anything that isn't a YouTube video id" do
    performance = @party.performances.new(guest: @party.guests.named("Jim"), video_id: "javascript:alert(1)", title: "Nope")
    assert_not performance.valid?
  end

  test "signing up asks the MC to write an introduction" do
    assert_enqueued_with(job: GenerateIntroJob) { sign_up_singer(@party, "Jim") }
  end

  test "finishing uses the AI's verdict when it arrived in time and posts its one-liner to the banner" do
    performance = sign_up_singer(@party, "Jim")
    performance.update!(verdict: { "headline" => "Bold", "roast" => "Custom burn", "ticker" => "Jim has left the building" })
    assert_difference -> { @party.shouts.where(source: "mc").count }, 1 do
      performance.finish!
    end
    assert_equal "Custom burn", performance.roast
    assert_equal "Jim has left the building", @party.shouts.recent.first.body
  end

  test "effect settings fall back to safe values when the verdict leaves them out or invents one" do
    performance = sign_up_singer(@party, "Jim")
    performance.update!(verdict: { "roast" => "x", "effect" => "explode-the-tv", "banner" => "nope" })
    assert_includes Performance::EFFECTS, performance.effect_name
    assert_includes Performance::BANNERS, performance.banner_name
    assert performance.effect_emojis.any?
    assert performance.effect_colors.all? { |color| color.match?(/\A#\h{6}\z/) }
  end
end
