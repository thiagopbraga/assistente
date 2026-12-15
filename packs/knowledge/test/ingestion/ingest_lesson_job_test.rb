require "test_helper"

class IngestLessonJobTest < ActiveJob::TestCase
  setup do
    @original_source = Knowledge.content_source
    Knowledge.content_source = lambda do |lesson_id|
      Knowledge::LessonContent.new(lesson_id: lesson_id, course_id: 1, title: "Aula #{lesson_id}", text: "[00:01] Uma fala.")
    end
  end

  teardown { Knowledge.content_source = @original_source }

  test "vai para a fila própria knowledge_ingestion" do
    assert_enqueued_with(job: Knowledge::Ingestion::IngestLessonJob, args: [ 4 ], queue: "knowledge_ingestion") do
      Knowledge::Ingestion::IngestLessonJob.perform_later(4)
    end
  end

  test "Document.ingest_later enfileira o job da aula" do
    assert_enqueued_with(job: Knowledge::Ingestion::IngestLessonJob, args: [ 4 ], queue: "knowledge_ingestion") do
      Knowledge::Document.ingest_later(4)
    end
  end

  test "ao rodar, cria o documento da aula" do
    Knowledge::Ingestion::IngestLessonJob.perform_now(4)

    assert_equal "Aula 4", Knowledge::Document.find_by!(lesson_id: 4).title
  end

  test "rodar duas vezes dá o mesmo resultado (idempotente)" do
    2.times { Knowledge::Ingestion::IngestLessonJob.perform_now(4) }

    assert_equal({ documents: 1, chunks: 1, embedded: 0 }, Knowledge.stats)
  end

  test "só um job por aula roda de cada vez" do
    assert_equal 1, Knowledge::Ingestion::IngestLessonJob.concurrency_limit
    assert_equal "4", Knowledge::Ingestion::IngestLessonJob.new(4).concurrency_key.split("/").last
  end

  test "configuração inválida descarta o job, sem retry" do
    Knowledge.content_source = ->(_lesson_id) { raise ArgumentError, "estratégia desconhecida" }

    assert_no_enqueued_jobs do
      Knowledge::Ingestion::IngestLessonJob.perform_now(4)
    end
  end

  test "se a fonte falhar, o job é reenfileirado com espera (retry com backoff)" do
    Knowledge.content_source = ->(_lesson_id) { raise "fonte fora do ar" }

    assert_enqueued_jobs 1, only: Knowledge::Ingestion::IngestLessonJob do
      Knowledge::Ingestion::IngestLessonJob.perform_now(4)
    end

    assert_not_nil enqueued_jobs.last["scheduled_at"]
  end
end
