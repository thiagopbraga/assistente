require "test_helper"
require "minitest/mock"

# A fiação entre catalog e knowledge: o evento do catálogo vira um job do knowledge.
class IngestionWiringTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @course = Catalog::Course.create!(title: "Curso de ingestão")
    @lesson = @course.lessons.create!(title: "Aula ligada", position: 1, transcript: "[00:05] Primeira fala.\n[00:40] Segunda fala.")
    clear_enqueued_jobs
  end

  test "mudar a transcrição enfileira a ingestão da aula, na fila do knowledge" do
    assert_enqueued_with(job: Knowledge::Ingestion::IngestLessonJob, args: [ @lesson.id ], queue: "knowledge_ingestion") do
      @lesson.update!(transcript: "[00:05] Texto novo.")
    end
  end

  test "de ponta a ponta: da aula do catálogo aos chunks do knowledge" do
    @lesson.materials.create!(title: "Resumo", body: "Texto do material")

    perform_enqueued_jobs(only: Knowledge::Ingestion::IngestLessonJob) # os embeddings ficam no embedding_wiring_test

    document = Knowledge::Document.find_by!(lesson_id: @lesson.id)
    assert_equal [ @course.id, "Aula ligada" ], [ document.course_id, document.title ]
    assert_includes document.content, "Primeira fala."
    assert_includes document.content, "Material: Resumo"
    assert_predicate document.chunks, :any?
    assert_equal 5, document.chunks.first.start_seconds
  end

  test "apagar a aula tira a cópia da busca" do
    Knowledge::Ingestion::IngestLessonJob.perform_now(@lesson.id)
    assert_equal 1, Knowledge::Document.count

    @lesson.destroy
    perform_enqueued_jobs(only: Knowledge::Ingestion::IngestLessonJob) # os embeddings ficam no embedding_wiring_test

    assert_equal 0, Knowledge::Document.count
  end

  test "se a fila falhar, o catálogo continua funcionando (Fail Independence)" do
    failing = ->(*) { raise "fila fora do ar" }
    errors = []
    reporter = Class.new { define_method(:report) { |error, **| errors << error } }.new
    Rails.error.subscribe(reporter)

    Knowledge::Ingestion::IngestLessonJob.stub(:perform_later, failing) do
      assert @lesson.update(title: "Título novo")
    end

    assert_equal "Título novo", @lesson.reload.title
    assert_equal [ "fila fora do ar" ], errors.map(&:message)
  ensure
    Rails.error.unsubscribe(reporter)
  end
end
