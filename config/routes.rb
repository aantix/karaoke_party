Rails.application.routes.draw do
  root "home#show"
  get "join", to: "home#join"

  resource :session
  resources :passwords, param: :token
  resource :registration, only: %i[new create]

  # The host's side: control room, the big screen, and everything it drives.
  resources :parties do
    resource :stage, only: :show do
      post :advance
      get :voice
    end
    scope module: :parties do
      resources :snaps, only: :create
      resources :performances, only: %i[update destroy]
      resources :jukebox_tracks, only: %i[update destroy]
      resources :shouts, only: :destroy
    end
  end

  # The guests' side: one link per party, no account needed.
  scope "p/:code", module: :crowd, as: :crowd do
    root "parties#show"
    resource :guest, only: :create
    resources :performances, only: %i[create destroy]
    resources :jukebox_tracks, only: :create
    resources :shouts, only: :create
    resource :album, only: :show
  end

  get "up" => "rails/health#show", as: :rails_health_check
end
