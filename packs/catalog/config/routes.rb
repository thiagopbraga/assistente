Catalog::Engine.routes.draw do
  resources :courses, only: %i[index show] do
    resources :lessons, only: :show do
      resource :completion, only: :create
    end
  end

  root to: "courses#index"
end
