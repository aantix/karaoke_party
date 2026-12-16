class Crowd::JukeboxTracksController < Crowd::BaseController
  before_action :require_guest

  def create
    track = @party.jukebox_tracks.new(video_params.merge(guest: @guest))
    if track.save
      redirect_to crowd_root_path(code: @party.code, tab: "lineup"), notice: "Added to the jukebox. It plays between singers."
    else
      redirect_back_or_to crowd_root_path(code: @party.code), alert: track.errors.full_messages.to_sentence
    end
  end
end
