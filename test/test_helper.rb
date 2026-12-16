ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

# Stands in for YouTube: returns whatever raw results a test hands it and remembers what was searched.
class FakeYoutubeClient
  attr_reader :searches

  def initialize(results = [], blocked: [], playlists: [])
    @results = results
    @blocked = blocked
    @playlists = playlists
    @searches = []
  end

  def playlists(terms)
    @searches << terms
    @playlists
  end

  def playlist_available?(playlist_id)
    !@blocked.include?(playlist_id)
  end

  def embeddable?(video_id)
    !@blocked.include?(video_id)
  end

  def search(terms, official: true)
    @searches << terms
    @results.respond_to?(:call) ? @results.call(terms) : @results
  end
end

module ActiveSupport
  class TestCase
    include ActiveJob::TestHelper

    parallelize(workers: :number_of_processors)
    fixtures :all

    teardown do
      Mc::Brain.backend = nil
      Mc::Voice.backend = nil
      Youtube::Search.client_override = nil
    end

    def video(id = "abcdefghijk", title: "ABBA - Dancing Queen (Karaoke Version)", channel: "Sing King", duration: "3:51")
      { video_id: id, title: title, channel: channel, duration: duration, thumbnail_url: "https://i.ytimg.com/vi/#{id}/mqdefault.jpg" }
    end

    def playlist(id = "PLaaaaaaaaaaaaaaaa", title: "90s Dance Party", channel: "DJ Dizzee", video_count: 94, samples: [ "Believe", "Barbie Girl" ])
      { playlist_id: id, title: title, channel: channel, video_count: video_count, samples: samples,
        thumbnail_url: "https://i.ytimg.com/vi/abcdefghijk/hq720.jpg" }
    end

    def sign_up_singer(party, name, title: "ABBA - Dancing Queen (Karaoke Version)", note: nil, video_id: "abcdefghijk")
      guest = party.guests.named(name)
      party.performances.create!(guest: guest, video_id: video_id, title: title, note: note)
    end

    # Walks a party from the dance floor to the moment the given singer is on stage.
    def put_on_stage(party)
      assert party.advance!(from: "jukebox")
      assert party.advance!(from: "callup")
      party.current_performance
    end

    def snap_upload
      Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/snap.jpg"), "image/jpeg")
    end
  end
end
