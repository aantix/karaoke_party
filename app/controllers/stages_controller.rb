# The big screen. One browser tab on the host's device plays the music, shows the show,
# and tells the server when a song ends or a countdown runs out.
class StagesController < ApplicationController
  before_action :set_party
  prepend_before_action :use_a_named_address, only: :show # before sign-in, so the host only signs in once

  def show
    @performance = @party.current_performance
    @up_next = @party.queue.includes(:guest).limit(4)
    @shouts = @party.shouts.recent.includes(:guest).limit(14)
    @snaps = @party.snaps.recent.with_attached_media.limit(24)
    render layout: "stage"
  end

  # The MC's spoken line for the current singer, as audio. Usually recorded ahead of time;
  # if not (a stock line stepped in at the last second) it is recorded on the spot.
  def voice
    performance = @party.performances.find(params[:performance_id])
    recording = performance.voice_for(params[:kind])
    return head :not_found unless recording&.attached?

    redirect_to rails_storage_proxy_path(recording)
  end

  def advance
    moved = @party.advance!(from: params[:from], event: params[:event].presence || "timer")
    render json: { moved: moved, phase: @party.phase }
  end

  private
    # YouTube refuses to play most music (karaoke tracks included) inside a page that was
    # opened by raw IP address. On the host's own computer "localhost" is the same place
    # and works, so send them there; for any other IP the stage shows how to fix it.
    def use_a_named_address
      if request.host.in?(%w[127.0.0.1 0.0.0.0 ::1 [::1]])
        redirect_to party_stage_url(params[:party_id], host: "localhost", port: request.port), allow_other_host: true
      else
        @opened_by_ip = request.host.match?(/\A(\d{1,3}\.){3}\d{1,3}\z/) || request.host.include?(":")
      end
    end

    def set_party
      @party = current_user.parties.find(params[:party_id])
    end
end
