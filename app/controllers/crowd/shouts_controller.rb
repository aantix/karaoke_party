class Crowd::ShoutsController < Crowd::BaseController
  before_action :require_guest
  rate_limit to: 6, within: 1.minute, with: -> { redirect_to crowd_root_path(code: params[:code], tab: "shout"), alert: "Save some for later. Try again in a minute." }

  def create
    shout = @party.shouts.new(guest: @guest, body: params[:body])
    if shout.save
      redirect_to crowd_root_path(code: @party.code, tab: "shout"), notice: "Posted. Watch the bottom of the big screen."
    else
      redirect_to crowd_root_path(code: @party.code, tab: "shout"), alert: "Messages need 1 to 140 characters."
    end
  end
end
