class PartiesController < ApplicationController
  before_action :set_party, only: %i[show edit update destroy]
  rate_limit to: 30, within: 1.minute, only: :show, if: -> { params[:playlist_q].present? },
             with: -> { redirect_to party_path(params[:id]), alert: "Easy on the searching. Give it a few seconds." }

  def index
    @parties = current_user.parties.order(created_at: :desc)
  end

  def show
    @queue = @party.queue.includes(:guest)
    @tracks = @party.jukebox_tracks.where(status: %w[queued playing]).includes(:guest).order(:created_at)
    @shouts = @party.shouts.recent.includes(:guest).limit(30)
    @playlist_query = params[:playlist_q].to_s.squish
    @playlists = Youtube::PlaylistSearch.new(@playlist_query).results if @playlist_query.present?
  end

  def new
    @party = current_user.parties.new(name: "#{current_user.display_name.capitalize}'s karaoke night")
  end

  def create
    @party = current_user.parties.new(party_params)
    if @party.save
      redirect_to @party, notice: "Party created. Open the stage on the screen everyone can see."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @party.update(party_params)
      redirect_to @party, notice: (@party.saved_change_to_playlist_url? ? "Playlist switched. The stage picks it up right away." : "Settings saved.")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @party.destroy
    redirect_to parties_path, notice: "\"#{@party.name}\" and its photos were deleted.", status: :see_other
  end

  private
    def set_party
      @party = current_user.parties.find(params[:id])
    end

    def party_params
      params.expect(party: [ :name, :location, :vibe, :playlist_url, :roasts_enabled, :roast_level, :camera_enabled,
                             :voice_enabled, :photo_roasts, :album_private, :break_seconds, social_networks: [] ])
    end
end
