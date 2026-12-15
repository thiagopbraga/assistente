require "test_helper"

class IngestLessonTest < ActiveSupport::TestCase
  Content = Knowledge::LessonContent

  setup do
    @text = "[00:05] Primeira fala da aula.\n[00:30] Segunda fala da aula.\n[01:00] Terceira fala da aula."
    @contents = { 1 => Content.new(lesson_id: 1, course_id: 9, title: "Aula 1", text: @text) }
    @source = ->(lesson_id) { @contents[lesson_id] }
    @chunker = Knowledge::Ingestion::Chunker.new(strategy: :segment, max_tokens: 100, overlap: 0)
  end

  def ingest(lesson_id = 1, chunker: @chunker)
    Knowledge::Ingestion::IngestLesson.new(lesson_id: lesson_id, source: @source, chunker: chunker).call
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

  test "mudar a configuração do chunker também refaz os chunks" do
    ingest
    window = Knowledge::Ingestion::Chunker.new(strategy: :window, max_tokens: 200, overlap: 0)

    result = ingest(chunker: window)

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

  test "Knowledge.stats conta documentos e chunks" do
    ingest

    assert_equal({ documents: 1, chunks: 3 }, Knowledge.stats)
  end
end
