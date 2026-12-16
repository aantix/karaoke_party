# Photos and short clips the stage camera takes while someone is singing.
class Parties::SnapsController < Parties::BaseController
  def create
    snap = @party.snaps.new(media: params[:media], performance: @party.performances.find_by(id: params[:performance_id]))
    if snap.save
      head :created
    else
      render json: { errors: snap.errors.full_messages }, status: :unprocessable_entity
    end
  end
end
