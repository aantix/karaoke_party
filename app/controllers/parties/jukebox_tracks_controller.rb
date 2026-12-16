class Parties::JukeboxTracksController < Parties::BaseController
  before_action :set_track

  # The stage reports when a requested track starts and finishes.
  def update
    status = params[:status].to_s
    return head :unprocessable_entity unless status.in?(%w[playing played])
    @track.mark!(status)
    head :no_content
  end

  def destroy
    @track.destroy
    redirect_to @party, notice: "Removed \"#{@track.title.truncate(40)}\" from the jukebox.", status: :see_other
  end

  private
    def set_track
      @track = @party.jukebox_tracks.find(params[:id])
    end
end
