Rails.application.routes.draw do
  root "equipment#index"

  resource :session, only: [:new, :create, :destroy]
  resources :equipment, only: [:index]
  resources :purchase_requests, only: [:index, :show, :new, :create]
  resources :purchased_equipments, only: [:index]

  namespace :admin do
    resources :users, only: [:index, :new, :create]
    resources :equipment, only: [:index, :new, :create, :edit, :update]
    resources :budgets, only: [:index, :new, :create, :edit, :update]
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
