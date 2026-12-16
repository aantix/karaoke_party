require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  test "guests with no account can connect, so their phones get live updates" do
    connect
    assert_nil connection.current_user
  end

  test "a signed-in host is recognised" do
    user = users(:one)
    cookies.signed[:session_id] = user.sessions.create!.id
    connect
    assert_equal user, connection.current_user
  end
end
