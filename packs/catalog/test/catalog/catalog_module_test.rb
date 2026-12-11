require "test_helper"

class CatalogModuleTest < ActiveSupport::TestCase
  test "o módulo catalog está carregado" do
    assert defined?(Catalog::Engine)
  end

  test "as tabelas do módulo catalog começam com catalog_" do
    assert_equal "catalog_", Catalog.table_name_prefix
  end
end
