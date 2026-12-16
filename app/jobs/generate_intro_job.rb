class GenerateIntroJob < ApplicationJob
  discard_on ActiveJob::DeserializationError

  def perform(performance)
    return unless Mc::Brain.enabled? && performance.status.in?(%w[queued called])
    intro = Mc::Writer.intro(performance)
    performance.update!(intro_line: intro) if intro
    performance.voice_for("intro") if intro # record it now so it plays the instant they're called up
  end
end
