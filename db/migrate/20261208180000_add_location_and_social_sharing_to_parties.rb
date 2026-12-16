class AddLocationAndSocialSharingToParties < ActiveRecord::Migration[8.1]
  def change
    add_column :parties, :location, :string
    # Which social networks the host has said highlights from this party may be posted to.
    add_column :parties, :social_networks, :json
  end
end
