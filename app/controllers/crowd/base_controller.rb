# Everything guests do happens under /p/:code with no account: a cookie remembers
# who they are at this party. In kiosk mode (the "add a song" panel on the shared
# screen) there is no single owner of the cookie, so each request names its singer.
class Crowd::BaseController < ApplicationController
  allow_unauthenticated_access
  before_action :set_party
  helper_method :current_guest, :kiosk?, :party_host?

  private
    def set_party
      @party = Party.find_by!(code: params[:code])
    end

    # True when the person looking is signed in as the host who owns this party.
    def party_host?
      authenticated? && current_user == @party.user
    end

    def album_open?
      !@party.album_private? || party_host?
    end
    helper_method :album_open?

    def kiosk?
      params[:kiosk].present?
    end

    def default_url_options
      kiosk? ? super.merge(kiosk: 1) : super
    end

    def current_guest
      return @current_guest if defined?(@current_guest)
      token = cookies.signed[guest_cookie]
      @current_guest = token && @party.guests.find_by(token: token)
    end

    def remember(guest)
      cookies.signed.permanent[guest_cookie] = { value: guest.token, httponly: true, same_site: :lax }
      @current_guest = guest
    end

    def guest_cookie
      "guest_#{@party.id}"
    end

    # Who is this request for? On a phone it's the cookie; on the shared screen it's the name typed in.
    def acting_guest
      if kiosk?
        name = params[:singer_name].to_s.squish
        name.present? ? @party.guests.named(name) : nil
      else
        current_guest
      end
    end

    def require_guest
      @guest = acting_guest
      return if @guest&.persisted?
      message = kiosk? ? "Add a name so we know who to call up." : "Tell us your name first."
      redirect_back_or_to crowd_root_path(code: @party.code), alert: message
    end

    def video_params
      params.expect(video: %i[video_id title channel thumbnail_url duration]).to_h.symbolize_keys
    end
end
