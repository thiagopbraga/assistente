require "test_helper"

class ChunkEmbeddingTest < ActiveSupport::TestCase
  # Vetor de 768 posições: os primeiros valores são os informados, o resto é zero.
  def vector(*head)
    head + Array.new(Knowledge::EMBEDDING_DIMENSIONS - head.size, 0.0)
  end

  setup do
    @document = Knowledge::Document.create!(lesson_id: 1, course_id: 1, title: "Aula", content: "texto", content_hash: "abc")
  end

  # O vetor sempre vem com a impressão digital (check constraint); por padrão, a do próprio texto.
  def create_chunk(position, content, embedding, fingerprint: Knowledge::Chunk.fingerprint_for(content))
    @document.chunks.create!(position: position, content: content, token_count: 3, embedding: embedding, embedding_fingerprint: fingerprint)
  end

  test "a coluna de embedding tem 768 dimensões e o índice é HNSW com cosseno" do
    column = Knowledge::Chunk.columns_hash["embedding"]
    index = ActiveRecord::Base.connection.indexes(:knowledge_chunks).find { |candidate| candidate.columns == [ "embedding" ] }

    assert_equal Knowledge::EMBEDDING_DIMENSIONS, column.limit
    assert_equal :hnsw, index.using
    assert_equal :vector_cosine_ops, index.opclasses
  end

  test "nearest_neighbors devolve os chunks do mais parecido para o menos parecido" do
    near = create_chunk(0, "perto", vector(1.0, 0.1))
    middle = create_chunk(1, "meio", vector(1.0, 1.0))
    far = create_chunk(2, "longe", vector(0.0, 1.0))

    result = Knowledge::Chunk.nearest_neighbors(:embedding, vector(1.0, 0.0), distance: "cosine").first(3)

    assert_equal [ near, middle, far ], result
    assert_operator result.first.neighbor_distance, :<, result.last.neighbor_distance
  end

  test "um vetor do tamanho errado é recusado" do
    chunk = @document.chunks.build(position: 0, content: "x", token_count: 1, embedding: [ 0.1, 0.2 ])

    assert_not chunk.valid?
  end

  test "embedded? só vale quando o vetor corresponde ao texto atual" do
    assert_not @document.chunks.create!(position: 0, content: "sem vetor", token_count: 2).embedded?

    chunk = create_chunk(1, "texto", vector(1.0), fingerprint: Knowledge::Chunk.fingerprint_for("outro texto"))
    assert_not chunk.embedded?

    chunk.update!(embedding_fingerprint: Knowledge::Chunk.fingerprint_for("texto"))
    assert_predicate chunk, :embedded?

    chunk.update!(content: "texto mudou")
    assert_not chunk.embedded?
  end

  test "o banco recusa vetor sem impressão digital e impressão digital sem vetor" do
    assert_raises(ActiveRecord::StatementInvalid) { create_chunk(0, "só vetor", vector(1.0), fingerprint: nil) }
    assert_raises(ActiveRecord::StatementInvalid) { create_chunk(1, "só impressão", nil) }
  end

  test "pending_embedding traz os chunks sem vetor em dia, sem ler os vetores" do
    current = create_chunk(0, "em dia", vector(1.0))
    stale = create_chunk(1, "velho", vector(1.0), fingerprint: Knowledge::Chunk.fingerprint_for("texto antigo"))
    missing = @document.chunks.create!(position: 2, content: "sem vetor", token_count: 2)

    pending = Knowledge::Chunk.pending_embedding

    assert_equal [ stale.id, missing.id ].sort, pending.map(&:id).sort
    assert_not_includes pending.map(&:id), current.id
    assert pending.none? { |chunk| chunk.has_attribute?(:embedding) }
  end

  test "Knowledge.stats só conta como embedded os vetores em dia" do
    create_chunk(0, "em dia", vector(1.0))
    create_chunk(1, "velho", vector(1.0), fingerprint: Knowledge::Chunk.fingerprint_for("texto antigo"))

    assert_equal({ documents: 1, chunks: 2, embedded: 1 }, Knowledge.stats)
  end

  test "a impressão digital muda com o modelo de embeddings" do
    before = Knowledge::Chunk.fingerprint_for("texto")
    original = Knowledge.embedding_model
    Knowledge.embedding_model = "outro-modelo"

    assert_not_equal before, Knowledge::Chunk.fingerprint_for("texto")
  ensure
    Knowledge.embedding_model = original
  end
end
