class AddAlbumPrivateToParties < ActiveRecord::Migration[8.1]
  def change
    # Albums are open to anyone with the party link unless the host locks them.
    add_column :parties, :album_private, :boolean, null: false, default: false
  end
end
