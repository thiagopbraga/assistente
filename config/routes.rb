Rails.application.routes.draw do
  # Cada módulo com telas é montado num prefixo próprio.
  mount Catalog::Engine, at: "/catalog"
  mount Assistant::Engine, at: "/assistant"
  mount Analytics::Engine, at: "/analytics"

  root to: redirect("/catalog")

  # Health check (usado por balanceadores e pelo deploy).
  get "up" => "rails/health#show", as: :rails_health_check
end
