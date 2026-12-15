require "test_helper"

class DocumentIngestionTest < ActiveJob::TestCase
  Content = Knowledge::LessonContent

  setup do
    @text = "[00:05] Primeira fala da aula.\n[00:30] Segunda fala da aula.\n[01:00] Terceira fala da aula."
    @contents = { 1 => Content.new(lesson_id: 1, course_id: 9, title: "Aula 1", text: @text) }
    @source = ->(lesson_id) { @contents[lesson_id] }
    @chunking = Knowledge::Chunking.new(strategy: :segment, max_tokens: 100, overlap: 0)
  end

  def ingest(lesson_id = 1, chunking: @chunking)
    Knowledge::Document.ingest_now(lesson_id, source: @source, chunking:)
  end

  test "cria o documento e os chunks" do
    result = ingest

    assert_equal :created, result.status
    document = Knowledge::Document.find_by!(lesson_id: 1)
    assert_equal [ 9, "Aula 1" ], [ document.course_id, document.title ]
    assert_equal 3, document.chunks.size
    assert_equal [ 5, 30, 60 ], document.chunks.map(&:start_seconds)
  end

  test "rodar de novo sem mudanças não mexe em nada" do
    ingest
    ids = Knowledge::Chunk.pluck(:id)

    result = ingest

    assert_equal :unchanged, result.status
    assert_equal ids, Knowledge::Chunk.pluck(:id)
  end

  test "quando o texto muda, os chunks são refeitos" do
    ingest
    @contents[1] = Content.new(lesson_id: 1, course_id: 9, title: "Aula 1", text: "[00:10] Só sobrou uma fala.")

    result = ingest

    assert_equal :updated, result.status
    assert_equal [ "Só sobrou uma fala." ], Knowledge::Chunk.order(:position).map(&:content)
    assert_equal 1, Knowledge::Document.count
  end

  test "mudar a configuração do chunking também refaz os chunks" do
    ingest
    window = Knowledge::Chunking.new(strategy: :window, max_tokens: 200, overlap: 0)

    result = ingest(chunking: window)

    assert_equal :updated, result.status
    assert_equal 1, Knowledge::Chunk.count
  end

  test "se a aula não existe mais, a cópia é removida" do
    ingest
    @contents.clear

    result = ingest

    assert_equal :removed, result.status
    assert_equal 0, Knowledge::Document.count
    assert_equal 0, Knowledge::Chunk.count
  end

  test "aula que ficou sem texto também perde a cópia" do
    ingest
    @contents[1] = Content.new(lesson_id: 1, course_id: 9, title: "Aula 1", text: "")

    assert_equal :removed, ingest.status
    assert_equal 0, Knowledge::Document.count
  end

  test "aula desconhecida e sem cópia não dá erro" do
    assert_equal :removed, ingest(999).status
  end

  test "Knowledge.stats conta documentos, chunks e chunks com vetor" do
    ingest

    assert_equal({ documents: 1, chunks: 3, embedded: 0 }, Knowledge.stats)
  end

  # Roda o bloco e devolve os jobs de embedding que ele enfileirou
  # (para os testes que conferem os argumentos; os outros usam assert_enqueued_jobs).
  def embed_jobs_enqueued_by
    clear_enqueued_jobs
    yield
    enqueued_jobs.select { |job| job["job_class"] == "Knowledge::Ingestion::EmbedChunkJob" }
  end

  def embed!(chunk, value)
    chunk.update!(embedding: Array.new(Knowledge::EMBEDDING_DIMENSIONS, value), embedding_fingerprint: Knowledge::Chunk.fingerprint_for(chunk.content))
  end

  test "pede o embedding de cada chunk novo, na fila do knowledge" do
    jobs = embed_jobs_enqueued_by { ingest }

    assert_equal 3, jobs.size
    assert(jobs.all? { |job| job["queue_name"] == "knowledge_ingestion" })
    assert_equal Knowledge::Chunk.order(:position).ids, jobs.map { |job| job["arguments"].first }
  end

  test "chunk com o mesmo texto aproveita o vetor que já existia" do
    ingest
    old = Knowledge::Chunk.find_by!(position: 0)
    embed!(old, 0.5)

    @contents[1] = Content.new(lesson_id: 1, course_id: 9, title: "Aula 1", text: "#{@text}\n[01:30] Quarta fala, nova.")
    jobs = embed_jobs_enqueued_by { ingest }

    first = Knowledge::Chunk.find_by!(position: 0)
    assert_not_equal old.id, first.id
    assert_equal old.content, first.content
    assert_predicate first, :embedded?
    assert_equal 0.5, first.embedding.first
    # só os 3 chunks sem vetor (2, 3 e o novo) foram pedidos, o primeiro não
    assert_equal 3, jobs.size
    assert_not_includes jobs.map { |job| job["arguments"].first }, first.id
  end

  test "vetor de outro modelo não é aproveitado" do
    ingest
    embed!(Knowledge::Chunk.find_by!(position: 0), 0.5)
    @contents[1] = Content.new(lesson_id: 1, course_id: 9, title: "Aula 1", text: "#{@text}\n[01:30] Quarta fala, nova.")

    original = Knowledge.embedding_model
    Knowledge.embedding_model = "outro-modelo"
    clear_enqueued_jobs

    assert_enqueued_jobs(4, only: Knowledge::Ingestion::EmbedChunkJob) { ingest }
    assert_nil Knowledge::Chunk.find_by!(position: 0).embedding
  ensure
    Knowledge.embedding_model = original
  end

  test "reingerir sem mudanças pede só os embeddings que ainda faltam" do
    ingest
    embed!(Knowledge::Chunk.find_by!(position: 0), 0.1)
    clear_enqueued_jobs

    assert_enqueued_jobs(2, only: Knowledge::Ingestion::EmbedChunkJob) { ingest }
  end

  test "aula removida não pede embeddings" do
    ingest
    @contents.clear
    clear_enqueued_jobs

    assert_no_enqueued_jobs(only: Knowledge::Ingestion::EmbedChunkJob) { ingest }
  end
end
