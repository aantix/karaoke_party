require "test_helper"

class HomeAndRegistrationTest < ActionDispatch::IntegrationTest
  test "the landing page pitches the app and offers a way in for hosts and guests" do
    get root_path
    assert_response :success
    assert_select "h1", /Your friends can't sing/
    assert_select "a[href=?]", new_registration_path, text: "Host a party"
    assert_select "form[action=?] input[name=code]", join_path
  end

  test "typing a party code takes a guest to that party, however sloppily it's typed" do
    get join_path, params: { code: " Funky Llama 42 " }
    assert_redirected_to crowd_root_path(code: "funky-llama-42")
  end

  test "a wrong code explains where to find the right one" do
    get join_path, params: { code: "nope" }
    assert_redirected_to root_path
    follow_redirect!
    assert_select ".toast-alert", /Check the code on the big screen/
  end

  test "signing up creates a host account and goes straight to planning a party" do
    assert_difference -> { User.count }, 1 do
      post registration_path, params: { user: { name: "Sam", email_address: "Sam@Example.com ", password: "singalong" } }
    end
    assert_redirected_to new_party_path
    assert_equal "sam@example.com", User.last.email_address
    follow_redirect!
    assert_response :success
  end

  test "sign-up problems are spelled out" do
    assert_no_difference -> { User.count } do
      post registration_path, params: { user: { name: "Sam", email_address: users(:one).email_address, password: "short" } }
    end
    assert_response :unprocessable_entity
    assert_select ".toast-alert li", /Email address has already been taken/
    assert_select ".toast-alert li", /Password is too short/
  end
end
