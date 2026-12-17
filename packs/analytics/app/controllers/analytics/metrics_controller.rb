module Analytics
  # Página interna de métricas, fechada por HTTP Basic (Analytics.metrics_user / metrics_password)
  # até existir um login de admin.
  class MetricsController < ApplicationController
    before_action :authenticate

    def show
      @report = Metrics.report
    end

    private
      def authenticate
        authenticate_or_request_with_http_basic("Analytics") do |user, password|
          ActiveSupport::SecurityUtils.secure_compare(user, Analytics.metrics_user) &
            ActiveSupport::SecurityUtils.secure_compare(password, Analytics.metrics_password)
        end
      end
  end
end
