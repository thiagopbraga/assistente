require "test_helper"
require "minitest/mock"

class RetrieverTest < ActiveSupport::TestCase
  # Vetor de 768 posições: os primeiros valores são os informados, o resto é zero.
  def vector(*head)
    head + Array.new(Knowledge::EMBEDDING_DIMENSIONS - head.size, 0.0)
  end

  setup do
    @routes = create_document(lesson_id: 1, course_id: 10, title: "Rotas", chunks: { "As rotas ligam URL a controller" => vector(1.0, 0.05), "Rotas aninhadas" => vector(1.0, 0.6) })
    @models = create_document(lesson_id: 2, course_id: 10, title: "Models", chunks: { "O model fala com o banco" => vector(0.0, 1.0) })
    @other_course = create_document(lesson_id: 3, course_id: 20, title: "Outro curso", chunks: { "Texto parecido de outro curso" => vector(1.0, 0.0) })
  end

  def create_document(lesson_id:, course_id:, title:, chunks:)
    document = Knowledge::Document.create!(lesson_id: lesson_id, course_id: course_id, title: title, content: "x", content_hash: "h#{lesson_id}")
    chunks.each_with_index do |(content, embedding), position|
      document.chunks.create!(position: position, content: content, token_count: 5, start_seconds: position * 30, embedding: embedding,
                             embedding_fingerprint: Knowledge::Chunk.fingerprint_for(content))
    end
    document
  end

  # Faz a "pergunta" virar este vetor (no lugar do Ollama).
  def search(question_vector, **options, &block)
    fake = ->(_text, kind: :document) { question_vector }
    Knowledge::Embedder.stub(:embed, fake) { return Knowledge.search(query: "pergunta", **options) }
  end

  test "devolve passagens do mais parecido para o menos, com a aula e o tempo" do
    passages = search(vector(1.0, 0.0), course_id: 10)

    assert_equal [ "As rotas ligam URL a controller", "Rotas aninhadas" ], passages.map(&:content)
    first = passages.first
    assert_equal [ 1, "Rotas", 0 ], [ first.lesson_id, first.lesson_title, first.start_seconds ]
    assert_operator first.score, :>, passages.last.score
    assert_operator first.score, :>, 0.9
  end

  test "filtra por curso" do
    passages = search(vector(1.0, 0.0), course_id: 20)

    assert_equal [ "Texto parecido de outro curso" ], passages.map(&:content)
  end

  test "filtra por aula" do
    passages = search(vector(0.0, 1.0), lesson_id: 2)

    assert_equal [ "O model fala com o banco" ], passages.map(&:content)
  end

  test "descarta o que passa do corte de distância" do
    passages = search(vector(0.0, 1.0), course_id: 10)

    assert_equal [ "O model fala com o banco" ], passages.map(&:content) # os de rotas estão longe demais
  end

  test "respeita o limite" do
    assert_equal 1, search(vector(1.0, 0.0), course_id: 10, limit: 1).size
  end

  test "ignora chunks que ainda não têm embedding" do
    @models.chunks.create!(position: 5, content: "sem vetor", token_count: 2)

    assert_not_includes search(vector(0.0, 1.0), lesson_id: 2).map(&:content), "sem vetor"
  end

  test "pergunta vazia não chama o modelo e devolve lista vazia" do
    explode = ->(*, **) { raise "não devia chamar o modelo" }

    Knowledge::Embedder.stub(:embed, explode) do
      assert_empty Knowledge.search(query: "   ", course_id: 10)
    end
  end

  test "sem nada parecido, devolve lista vazia" do
    assert_empty search(vector(-1.0, -1.0), course_id: 10)
  end
end
