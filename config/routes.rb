Rails.application.routes.draw do
  resource :session, only: %i[ new create destroy ]
  resource :registration, only: %i[ new create ]
  resource :account_switch, only: :create
  resources :passwords, param: :token

  resources :clients
  resources :invoices do
    resources :payment_attempts, only: :create
    member do
      post :issue
      post :void
      post :generate_pdf
      get :pdf, action: :download_pdf
    end
  end
  resources :ai_extractions, path: "order_uploads", only: %i[ index show new create ] do
    member do
      post :confirm
    end
  end
  resources :memberships, only: %i[ index create update destroy ]
  resources :audit_logs, only: :index

  namespace :webhooks do
    post "payments/:provider", to: "payments#create", as: :payments
  end

  get "signup", to: "registrations#new", as: :signup
  get "up" => "rails/health#show", as: :rails_health_check

  root "dashboard#show"
end
