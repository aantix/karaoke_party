require "test_helper"

# Capybara 3.40 wipes browser storage between tests with a wildcard origin that current
# Chrome rejects. Fall back to clearing cookies and blanking the page, which is all these tests need.
Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
  def reset!
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    @browser&.manage&.delete_all_cookies
    @browser&.navigate&.to("about:blank")
  end
end)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # YouTube only plays music inside pages opened by name, not by IP address, so serve the test app as "localhost".
  served_by host: "localhost", port: 31873

  # A real (headless) Chrome with a pretend camera, allowed to play sound without a tap.
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1280, 720 ] do |options|
    options.add_argument("--autoplay-policy=no-user-gesture-required")
    options.add_argument("--use-fake-ui-for-media-stream")
    options.add_argument("--use-fake-device-for-media-stream")
    options.add_argument("--mute-audio")
  end

  def sign_in(user, password: "password")
    visit new_session_path
    fill_in "Email", with: user.email_address
    fill_in "Password", with: password
    click_button "Sign in"
    assert_text "Your parties"
  end
end
