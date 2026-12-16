class HomeController < ApplicationController
  allow_unauthenticated_access

  def show
    resume_session
  end

  # Guests can type the party code from the TV instead of scanning it.
  def join
    code = params[:code].to_s.strip.downcase.gsub(/\s+/, "-")
    if (party = Party.find_by(code: code))
      redirect_to crowd_root_path(code: party.code)
    else
      redirect_to root_path, alert: "No party goes by \"#{params[:code].to_s.truncate(40)}\". Check the code on the big screen."
    end
  end
end
