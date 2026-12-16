# Runs while the singer is still on stage, so the verdict is waiting when the song ends.
class GenerateVerdictJob < ApplicationJob
  discard_on ActiveJob::DeserializationError

  def perform(performance)
    return unless Mc::Brain.enabled? && performance.status == "singing"

    verdict = with_photo(performance) { |path| Mc::Writer.verdict(performance, image: path) }
    return unless verdict

    # The song may have ended while we were thinking; a stock verdict is already on screen, so leave it be.
    saved = performance.with_lock do
      performance.status == "singing" && performance.update!(verdict: verdict)
    end
    performance.voice_for("verdict") if saved # recorded while they're still singing
  end

  private
    def with_photo(performance)
      snap = performance.party.photo_roasts? ? performance.snaps.photos.recent.first : nil
      return yield(nil) unless snap&.media&.attached?
      snap.media.open { |file| yield(file.path) }
    end
end
