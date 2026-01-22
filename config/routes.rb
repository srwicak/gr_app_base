# frozen_string_literal: true

Rails.application.routes.draw do
  # Devise routes for user authentication
  devise_for :users, controllers: {
    sessions: 'users/sessions',
    passwords: 'users/passwords',
    unlocks: 'users/unlocks'
  }

  # Root path - Public landing page
  root 'home#index'

  # Dashboard (authenticated)
  get 'dashboard', to: 'dashboard#index'
  get 'dashboard/unit/:id', to: 'dashboard#show_unit', as: :dashboard_unit
  get 'dashboard/map_data', to: 'dashboard#map_data', defaults: { format: :json }
  get 'dashboard/statistics', to: 'dashboard#statistics'

  # Document Validation (hierarchical validation by parent unit)
  resources :document_validations, only: %i[index show] do
    member do
      post :validate
      post :validate_all
      post :bulk_validate
      delete :invalidate
    end
  end

  # Profile & Password Management
  namespace :profile do
    resource :password, only: %i[edit update], controller: 'passwords'
    get 'password', to: redirect('/profile/password/edit')
  end

  # Health check endpoint for Docker
  get 'up' => 'rails/health#show', as: :rails_health_check
  get 'stress_cpu', to: 'home#stress_cpu'

  # Notifications (real-time)
  resources :notifications, only: [:index] do
    member do
      post :mark_as_read
      delete :dismiss
    end
    collection do
      get :unread_count
      post :mark_all_as_read
    end
  end

  # Cross-Unit Management (for DPP & DPW)
  resources :cross_unit_management, only: [:index] do
    collection do
      get :units_by_parent # AJAX endpoint for cascading dropdown
      get :unit_details    # AJAX endpoint for unit status details
    end
  end

  # DNAGR Lookup (for member registration)
  resources :dnagr_lookups, only: [:show] do
    collection do
      post :validate
      post :batch
    end
  end

  # Party Units
  resources :party_units do
    member do
      post :submit
      post :verify
      post :reject
      post :generate_sk # Placeholder for SK generation

      # SK Workflow endpoints
      post :request_sk           # Unit requests SK
      get :download_blank_sk     # DPP downloads blank SK
      post :upload_signed_sk     # DPP uploads signed SK
      post :save_sk_details      # Save SK Number & Date
    end
    resources :members, only: %i[index new create edit update destroy] do
      collection do
        get :check_nik
      end
    end
    resources :documents do
      member do
        post :approve
        post :reject
        get :download
      end

      collection do
        get :bulk_download
      end
    end

    resource :statistics, only: [:show] do
      post :recalculate
    end
  end

  # SK Settings (Template & Numbering Management for DPP/DPW)
  resources :sk_settings, only: %i[index create update]

  # SK Management Console (Todo List for DPP/DPW Admin)
  resources :sk_admins, only: %i[index show] do
    member do
      get :process_request # Show processing page (alias for show)
    end
    collection do
      get :registry # List all SK with links to blank/signed files
    end
  end

  # Regions (read-only for reference)
  resources :regions, only: %i[index show]

  # Audit Logs (admin only)
  resources :audit_logs, only: %i[index show]

  # Internal User Management (same level - DPP adds DPP users)
  namespace :internal do
    resources :users, only: %i[index new create show] do
      member do
        get :send_whatsapp
      end
    end
  end

  # Subordinate User Management (one level down - DPP→DPW, DPW→DPD, etc)
  resources :users, only: %i[index show new create edit update destroy] do
    member do
      get :send_whatsapp
    end
    collection do
      get :send_whatsapp_with_password
    end
  end

  # Bulk User Setup (for all direct children at once)
  resource :user_setup, only: %i[new create], controller: 'user_setups' do
    post :verify_password, on: :collection
  end

  # User management (admin only - legacy)
  namespace :admin do
    resources :users do
      member do
        post :unlock
      end
    end
  end

  # API endpoints (optional for future mobile app)
  namespace :api do
    namespace :v1 do
      resources :party_units, only: %i[index show]
      resources :members, only: %i[index show create update]
      resources :documents, only: %i[index show create]
    end
  end
end
