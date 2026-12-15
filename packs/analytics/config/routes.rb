Analytics::Engine.routes.draw do
  # /analytics/metrics
  resource :metrics, only: :show
end
