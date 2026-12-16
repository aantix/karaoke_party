class Crowd::PartiesController < Crowd::BaseController
  TABS = %w[sing jukebox shout lineup].freeze
  rate_limit to: 40, within: 1.minute, only: :show, if: -> { params[:q].present? },
             with: -> { redirect_to crowd_root_path(code: params[:code]), alert: "Easy on the searching. Give it a few seconds." }

  def show
    return render :join unless kiosk? || current_guest

    @tab = params[:tab].presence_in(TABS) || "sing"
    @query = params[:q].to_s.squish
    @results = Youtube::Search.new(@query, kind: @tab == "jukebox" ? "jukebox" : "karaoke").results if @query.present? && @tab.in?(%w[sing jukebox])
    @queue = @party.queue.includes(:guest)
    @tracks = @party.jukebox_tracks.queued.includes(:guest).order(:created_at)
    @shouts = @party.shouts.recent.includes(:guest).limit(8)
  end
end
