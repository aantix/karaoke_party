# Anything that changes inside a party tells every screen watching that party
# (the stage, the control room, guests' phones) to morph to the new state.
module RefreshesParty
  extend ActiveSupport::Concern

  included do
    after_commit :refresh_party_screens
  end

  private
    def refresh_party_screens
      owner = party # nil when the whole party is being deleted along with this record
      owner.broadcast_refresh_later if owner && !owner.destroyed?
    end
end
