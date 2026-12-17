require "test_helper"
require "minitest/mock"

class HybridSearchTest < ActiveSupport::TestCase
  def vector(*head)
    head + Array.new(Knowledge::EMBEDDING_DIMENSIONS - head.size, 0.0)
  end

  setup do
    document = Knowledge::Document.create!(lesson_id: 1, course_id: 10, title: "Rotas", content: "x", content_hash: "h1")
    # Parecido por significado com a pergunta (vetor), mas sem a palavra "roteador":
    @by_meaning = add_chunk(document, 0, "As rotas ligam cada URL a um controller", vector(1.0, 0.0))
    # Tem a palavra "roteador", mas o vetor está longe:
    @by_words = add_chunk(document, 1, "Uma requisição chega ao roteador, que escolhe a action", vector(0.0, 1.0))
    # Nada a ver:
    @unrelated = add_chunk(document, 2, "O model conversa com o banco de dados", vector(0.0, -1.0))
  end

  def add_chunk(document, position, content, embedding)
    document.chunks.create!(position: position, content: content, token_count: 8, embedding: embedding,
                            embedding_fingerprint: Knowledge::Chunk.fingerprint_for(content))
  end

  def search(question_vector, query, **options)
    fake = ->(_text, kind: :document) { question_vector }
    Knowledge::Embedder.stub(:embed, fake) do
      return Knowledge::Search.new(strategy: :hybrid).call(query: query, **options)
    end
  end

  test "acha por significado o que não tem a palavra" do
    contents = search(vector(1.0, 0.0), "como funcionam as rotas", course_id: 10).map(&:content)

    assert_includes contents, @by_meaning.content
  end

  test "acha por palavra o que o vetor não alcança" do
    contents = search(vector(1.0, 0.0), "como funciona o roteador", course_id: 10).map(&:content)

    assert_includes contents, @by_words.content
    assert_not_includes contents, @unrelated.content
  end

  test "quem aparece nas duas listas fica na frente" do
    both = add_chunk(Knowledge::Document.first, 3, "O roteador liga a URL ao controller", vector(1.0, 0.0))

    passages = search(vector(1.0, 0.0), "roteador", course_id: 10)

    assert_equal both.content, passages.first.content
    assert_operator passages.first.score, :<=, 1.0
  end

  test "perguntas só com palavras muito curtas ou símbolos não quebram a busca" do
    assert_nothing_raised { search(vector(1.0, 0.0), "?! ' | & ( )", course_id: 10) }
  end

  test "sem nada perto por significado, palavras em comum não trazem trechos" do
    # "roteador" aparece num chunk, mas a pergunta está longe de tudo por significado:
    # o assistente deve responder "não encontrei" sem chamar o modelo.
    assert_empty search(vector(0.0, 0.0, 1.0), "como funciona o roteador", course_id: 10)
  end

  test "Knowledge.search usa a estratégia configurada" do
    original = Knowledge.search_strategy
    fake = ->(_text, kind: :document) { vector(1.0, 0.0) }

    Knowledge::Embedder.stub(:embed, fake) do
      Knowledge.search_strategy = :vector
      assert_not_includes Knowledge.search(query: "roteador", course_id: 10).map(&:content), @by_words.content

      Knowledge.search_strategy = :hybrid
      assert_includes Knowledge.search(query: "roteador", course_id: 10).map(&:content), @by_words.content
    end
  ensure
    Knowledge.search_strategy = original
  end

  test "Knowledge.search aceita estratégia e corte na chamada, sem mudar a configuração" do
    fake = ->(_text, kind: :document) { vector(1.0, 0.0) }

    Knowledge::Embedder.stub(:embed, fake) do
      assert_includes Knowledge.search(query: "roteador", course_id: 10, strategy: :hybrid).map(&:content), @by_words.content
      assert_empty Knowledge.search(query: "roteador", course_id: 10, strategy: :hybrid, max_distance: -1.0)
    end
  end
end
