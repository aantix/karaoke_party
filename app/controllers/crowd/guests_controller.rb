class Crowd::GuestsController < Crowd::BaseController
  def create
    guest = @party.guests.new(name: params[:name])
    if guest.save
      remember guest
      redirect_to crowd_root_path(code: @party.code)
    else
      redirect_to crowd_root_path(code: @party.code), alert: "We need a name to call you up with (24 letters or fewer)."
    end
  end
end
