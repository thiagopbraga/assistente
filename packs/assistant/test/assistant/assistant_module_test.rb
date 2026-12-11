require "test_helper"

class AssistantModuleTest < ActiveSupport::TestCase
  test "o módulo assistant está carregado" do
    assert defined?(Assistant::Engine)
  end

  test "as tabelas do módulo assistant começam com assistant_" do
    assert_equal "assistant_", Assistant.table_name_prefix
  end
end
