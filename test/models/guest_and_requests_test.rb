require "test_helper"

class GuestAndRequestsTest < ActiveSupport::TestCase
  setup { @party = parties(:danas) }

  test "singers added from the shared screen are matched by name, ignoring case and stray spaces" do
    jim = @party.guests.named("Jim")
    assert_equal jim, @party.guests.named("  jim ")
    assert_not_equal jim, parties(:mikes).guests.named("Jim"), "names are per party"
    assert jim.token.present?
  end

  test "a jukebox track that starts playing retires the one before it" do
    guest = @party.guests.named("Ana")
    first = @party.jukebox_tracks.create!(guest: guest, video_id: "aaaaaaaaaaa", title: "First")
    second = @party.jukebox_tracks.create!(guest: guest, video_id: "bbbbbbbbbbb", title: "Second")
    assert_equal first, @party.next_jukebox_track

    first.mark!("playing")
    assert_equal second, @party.next_jukebox_track
    second.mark!("playing")
    assert_equal "played", first.reload.status
    assert_nil @party.next_jukebox_track
  end

  test "a guest can only queue three jukebox picks at once" do
    guest = @party.guests.named("Ana")
    3.times { |i| @party.jukebox_tracks.create!(guest: guest, video_id: "aaaaaaaaaa#{i}", title: "Pick #{i}") }
    assert_not @party.jukebox_tracks.new(guest: guest, video_id: "ccccccccccc", title: "Greedy").valid?
  end

  test "banner messages are short and say who sent them" do
    shout = @party.shouts.create!(guest: @party.guests.named("Ana"), body: "  Mike,   sing   already ")
    assert_equal "Mike, sing already", shout.body
    assert_equal "Ana", shout.author
    assert_equal "The MC", @party.shouts.create!(source: "mc", body: "Hello").author
    assert_not @party.shouts.new(body: "x" * 141).valid?
  end

  test "snaps accept photos and clips and refuse anything else" do
    photo = @party.snaps.create!(media: snap_upload)
    assert_equal "photo", photo.kind

    clip = @party.snaps.new
    clip.media.attach(io: StringIO.new("fake webm bytes"), filename: "clip.webm", content_type: "video/webm;codecs=vp9", identify: false)
    assert clip.save
    assert clip.video?

    script = @party.snaps.new
    script.media.attach(io: StringIO.new("<script>"), filename: "x.html", content_type: "text/html", identify: false)
    assert_not script.valid?
    assert_not @party.snaps.new.valid?
  end
end
