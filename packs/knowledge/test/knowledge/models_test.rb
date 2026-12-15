require "test_helper"

class KnowledgeModelsTest < ActiveSupport::TestCase
  def create_document(lesson_id: 1)
    Knowledge::Document.create!(lesson_id: lesson_id, course_id: 1, title: "Aula", content: "texto", content_hash: "abc")
  end

  test "as tabelas têm o prefixo do módulo" do
    assert_equal "knowledge_documents", Knowledge::Document.table_name
    assert_equal "knowledge_chunks", Knowledge::Chunk.table_name
  end

  test "só existe um documento por aula" do
    create_document

    assert_not Knowledge::Document.new(lesson_id: 1, course_id: 1, title: "Outra", content: "x", content_hash: "y").valid?
    assert_raises(ActiveRecord::RecordNotUnique) do
      Knowledge::Document.new(lesson_id: 1, course_id: 1, title: "Outra", content: "x", content_hash: "y").save!(validate: false)
    end
  end

  test "os chunks vêm na ordem da posição e saem junto com o documento" do
    document = create_document
    document.chunks.create!(position: 1, content: "segundo", token_count: 2)
    document.chunks.create!(position: 0, content: "primeiro", token_count: 2)

    assert_equal %w[primeiro segundo], document.chunks.reload.map(&:content)
    assert_difference -> { Knowledge::Chunk.count }, -2 do
      document.destroy
    end
  end

  test "a posição do chunk é única dentro do documento" do
    document = create_document
    document.chunks.create!(position: 0, content: "a", token_count: 1)

    assert_not document.chunks.build(position: 0, content: "b", token_count: 1).valid?
  end

  test "o banco recusa posição negativa e token_count zero" do
    document = create_document

    assert_raises(ActiveRecord::StatementInvalid) do
      document.chunks.build(position: -1, content: "a", token_count: 1).save!(validate: false)
    end
    assert_raises(ActiveRecord::StatementInvalid) do
      document.chunks.build(position: 0, content: "a", token_count: 0).save!(validate: false)
    end
  end
end
