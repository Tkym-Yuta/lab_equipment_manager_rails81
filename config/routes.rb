Rails.application.routes.draw do
  root "equipment#index"
  # 認証
  get "/login", to: "sessions#new"
  post "/login", to: "sessions#create"
  delete "/logout", to: "sessions#destroy"
  # 一般メンバー・管理者共通
  get "/guide", to: "pages#guide"
  resources :equipment, only: [ :index ]
  resources :purchase_requests, only: [ :index, :show, :new, :create ]
  resources :purchased_equipments, only: [ :index ]
  # 管理者専用
  namespace :admin do
    resources :users, only: [ :index, :new, :create ] do
      patch :update_status, on: :member
    end
    resources :equipment, only: [ :index, :new, :create, :edit, :update ]
    resources :budgets, only: [ :index, :new, :create, :edit, :update ]

    resources :purchase_requests, only: [] do
      member do
        patch :approve
        patch :reject
        patch :confirm_purchase
        patch :cancel
      end
    end
  end
end
