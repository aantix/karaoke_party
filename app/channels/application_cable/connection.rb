module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    # Guests have no account, so anyone may connect. What a connection can listen to is
    # protected separately: Turbo only accepts stream names signed by this app, and a
    # page only contains the signed name for the party it belongs to.
    def connect
      self.current_user = Session.find_by(id: cookies.signed[:session_id])&.user
    end
  end
end
