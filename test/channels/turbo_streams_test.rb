require "test_helper"

class TurboStreamsTest < ActionCable::Channel::TestCase
  tests Turbo::StreamsChannel

  test "a page can listen to its own party, using the signed name the server gave it" do
    party = parties(:danas)
    subscribe signed_stream_name: Turbo::StreamsChannel.signed_stream_name(party)
    assert subscription.confirmed?
    assert_has_stream party.to_gid_param
  end

  test "guessing another party's stream name gets nowhere" do
    subscribe signed_stream_name: parties(:mikes).to_gid_param
    assert subscription.rejected?
  end
end
