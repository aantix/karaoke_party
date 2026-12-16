class Crowd::PerformancesController < Crowd::BaseController
  before_action :require_guest, only: :create

  def create
    performance = @party.performances.new(video_params.merge(guest: @guest, note: params[:note]))
    if performance.save
      redirect_to crowd_root_path(code: @party.code, tab: "lineup"),
                  notice: "#{kiosk? ? "#{@guest.name} is" : "You're"} in line at number #{performance.position_in_line}. Warm up those pipes."
    else
      redirect_back_or_to crowd_root_path(code: @party.code), alert: performance.errors.full_messages.to_sentence
    end
  end

  # Guests can back out of their own song while it's still waiting.
  def destroy
    performance = current_guest&.performances&.queued&.find_by(id: params[:id])
    performance&.destroy
    redirect_to crowd_root_path(code: @party.code, tab: "lineup"),
                notice: (performance ? "Your song was pulled from the line." : nil), status: :see_other
  end
end
