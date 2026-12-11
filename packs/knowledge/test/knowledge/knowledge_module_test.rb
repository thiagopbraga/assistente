require "test_helper"

class KnowledgeModuleTest < ActiveSupport::TestCase
  test "o módulo knowledge está carregado" do
    assert defined?(Knowledge::Engine)
  end

  test "as tabelas do módulo knowledge começam com knowledge_" do
    assert_equal "knowledge_", Knowledge.table_name_prefix
  end
end
