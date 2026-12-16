class Parties::PerformancesController < Parties::BaseController
  before_action :set_performance

  # Move a singer to the front of the line.
  def update
    @performance.bump!
    redirect_to @party, notice: "#{@performance.singer_name} is up next."
  end

  def destroy
    @performance.destroy
    redirect_to @party, notice: "Removed #{@performance.singer_name}'s song from the line.", status: :see_other
  end

  private
    def set_performance
      @performance = @party.performances.queued.find(params[:id])
    end
end
