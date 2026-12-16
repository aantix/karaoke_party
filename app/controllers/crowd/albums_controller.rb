class Crowd::AlbumsController < Crowd::BaseController
  # Public by default: anyone with the party link can look. A host can lock it so only they can.
  def show
    return render :private, status: :forbidden unless album_open?

    @performances = @party.performances.done.includes(:guest, snaps: { media_attachment: :blob }).order(:finished_at)
    @loose_snaps = @party.snaps.where(performance_id: nil).with_attached_media.order(:created_at)
  end
end
