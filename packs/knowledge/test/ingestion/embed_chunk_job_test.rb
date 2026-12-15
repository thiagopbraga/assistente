require "test_helper"
require "minitest/mock"

class EmbedChunkJobTest < ActiveJob::TestCase
  def vector(*head)
    head + Array.new(Knowledge::EMBEDDING_DIMENSIONS - head.size, 0.0)
  end

  setup do
    document = Knowledge::Document.create!(lesson_id: 1, course_id: 1, title: "Aula", content: "texto", content_hash: "abc")
    @chunk = document.chunks.create!(position: 0, content: "Convenção sobre configuração", token_count: 7)
    @calls = []
  end

  # Troca o Embedder por um falso, que anota o que recebeu.
  def with_fake_embedder(result = vector(1.0, 2.0), &block)
    fake = lambda do |text, kind: :document|
      @calls << { text: text, kind: kind }
      result
    end
    Knowledge::Embedder.stub(:embed, fake, &block)
  end

  test "vai para a fila própria knowledge_ingestion" do
    assert_enqueued_with(job: Knowledge::Ingestion::EmbedChunkJob, args: [ @chunk.id ], queue: "knowledge_ingestion") do
      Knowledge::Ingestion::EmbedChunkJob.perform_later(@chunk.id)
    end
  end

  test "só um job por chunk roda de cada vez" do
    assert_equal 1, Knowledge::Ingestion::EmbedChunkJob.concurrency_limit
    assert_equal @chunk.id.to_s, Knowledge::Ingestion::EmbedChunkJob.new(@chunk.id).concurrency_key.split("/").last
  end

  test "Chunk#embed_later enfileira o job do chunk" do
    assert_enqueued_with(job: Knowledge::Ingestion::EmbedChunkJob, args: [ @chunk.id ], queue: "knowledge_ingestion") do
      @chunk.embed_later
    end
  end

  test "grava o vetor do chunk, pedindo o embedding como documento" do
    with_fake_embedder { Knowledge::Ingestion::EmbedChunkJob.perform_now(@chunk.id) }

    @chunk.reload
    assert_predicate @chunk, :embedded?
    assert_equal [ 1.0, 2.0 ], @chunk.embedding.first(2)
    assert_equal [ { text: "Convenção sobre configuração", kind: :document } ], @calls
  end

  test "não chama o modelo de novo quando o vetor já está em dia (idempotente)" do
    with_fake_embedder do
      2.times { Knowledge::Ingestion::EmbedChunkJob.perform_now(@chunk.id) }
    end

    assert_equal 1, @calls.size
  end

  test "chama o modelo de novo quando o texto do chunk mudou" do
    with_fake_embedder do
      Knowledge::Ingestion::EmbedChunkJob.perform_now(@chunk.id)
      @chunk.update!(content: "Texto novo")
      Knowledge::Ingestion::EmbedChunkJob.perform_now(@chunk.id)
    end

    assert_equal 2, @calls.size
  end

  test "chunk que não existe mais (aula reingerida) é ignorado sem erro" do
    assert_nothing_raised { Knowledge::Ingestion::EmbedChunkJob.perform_now(0) }
    assert_no_enqueued_jobs
  end

  test "se o modelo falhar, o job é reenfileirado com espera" do
    failing = ->(*, **) { raise "Ollama fora do ar" }

    Knowledge::Embedder.stub(:embed, failing) do
      assert_enqueued_jobs 1, only: Knowledge::Ingestion::EmbedChunkJob do
        Knowledge::Ingestion::EmbedChunkJob.perform_now(@chunk.id)
      end
    end

    assert_not_nil enqueued_jobs.last["scheduled_at"]
    assert_not @chunk.reload.embedded?
  end

  test "vetor com o número errado de dimensões descarta o job, sem retry" do
    wrong = ->(*, **) { raise Knowledge::Embedder::DimensionMismatch, "384 em vez de 768" }

    Knowledge::Embedder.stub(:embed, wrong) do
      assert_no_enqueued_jobs { Knowledge::Ingestion::EmbedChunkJob.perform_now(@chunk.id) }
    end
  end
end
