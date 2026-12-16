require "application_system_test_case"

# The host running the party from their phone while the stage plays on another device.
class ControlRoomTest < ApplicationSystemTestCase
  setup do
    @party = parties(:danas)
    Youtube::Search.client_override = FakeYoutubeClient.new(playlists: [
      playlist("PLaaaaaaaaaaaaaaaa", title: "80s & 90s Dance Music Hits Playlist - Greatest 1980's & 1990's Dance Songs", channel: "Redlist Decades"),
      playlist("PLbbbbbbbbbbbbbbbb", title: "Yacht Rock", samples: [])
    ])
    sign_up_singer(@party, "Bartholomew Longname III", title: "Meat Loaf - I'd Do Anything for Love (But I Won't Do That) (Karaoke Version)")
    sign_in users(:one)
    page.driver.browser.manage.window.resize_to(430, 932)
  end

  teardown { page.driver.browser.manage.window.resize_to(1280, 720) }

  test "finding and switching playlists on a phone" do
    visit party_path(@party)
    fill_in "Find a playlist", with: "dance hits"
    click_button "Search"

    assert_selector "#playlist li", count: 2
    assert_text "94 videos by Redlist Decades"
    assert_not evaluate_script("document.documentElement.scrollWidth > window.innerWidth"), "nothing should spill off the side of a phone screen"

    within(find("#playlist li", text: "Yacht Rock")) { click_button "Play this" }
    assert_text "Playlist switched. The stage picks it up right away."
    assert_equal "PLbbbbbbbbbbbbbbbb", @party.reload.playlist_id
  end
end
