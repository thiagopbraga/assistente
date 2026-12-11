require "test_helper"

class AnalyticsModuleTest < ActiveSupport::TestCase
  test "o módulo analytics está carregado" do
    assert defined?(Analytics::Engine)
  end

  test "as tabelas do módulo analytics começam com analytics_" do
    assert_equal "analytics_", Analytics.table_name_prefix
  end
end
