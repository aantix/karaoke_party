class GenerateBanterJob < ApplicationJob
  discard_on ActiveJob::DeserializationError

  def perform(party)
    return unless Mc::Brain.enabled?
    lines = Mc::Writer.banter(party)
    party.update!(banter: lines) if lines
  end
end
