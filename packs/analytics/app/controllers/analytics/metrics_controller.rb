module Analytics
  # Página interna de métricas. No MVP é aberta; em produção, ficaria atrás de um login de admin.
  class MetricsController < ApplicationController
    def show
      @report = Metrics.new.call
    end
  end
end
