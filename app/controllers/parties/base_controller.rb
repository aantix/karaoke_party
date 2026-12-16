class Parties::BaseController < ApplicationController
  before_action :set_party

  private
    def set_party
      @party = current_user.parties.find(params[:party_id])
    end
end
