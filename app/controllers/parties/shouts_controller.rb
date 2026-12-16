class Parties::ShoutsController < Parties::BaseController
  def destroy
    @party.shouts.find(params[:id]).destroy
    redirect_to @party, notice: "Message removed from the banner.", status: :see_other
  end
end
