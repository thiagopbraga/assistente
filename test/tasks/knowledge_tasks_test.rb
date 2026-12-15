require "test_helper"

class KnowledgeTasksTest < ActiveJob::TestCase
  setup do
    Rails.application.load_tasks unless Rake::Task.task_defined?("knowledge:ingest:all")
    @course = Catalog::Course.create!(title: "Curso de tarefas")
    @lessons = Array.new(2) { |index| @course.lessons.create!(title: "Aula #{index}", position: index + 1, transcript: "[00:01] Fala #{index}.") }
    clear_enqueued_jobs
  end

  def run_task(name)
    task = Rake::Task[name]
    task.reenable
    capture_io { task.invoke }.first
  end

  test "knowledge:ingest:all enfileira uma ingestão por aula" do
    total = Catalog::Lesson.count
    output = nil

    assert_enqueued_jobs total, only: Knowledge::Ingestion::IngestLessonJob do
      output = run_task("knowledge:ingest:all")
    end

    assert_match "#{total} aulas enfileiradas", output
  end

  test "knowledge:ingest:now ingere sem fila e knowledge:stats mostra o resultado" do
    output = run_task("knowledge:ingest:now")

    @lessons.each do |lesson|
      assert Knowledge::Document.exists?(lesson_id: lesson.id)
      assert_match "aula #{lesson.id}: created", output
    end
    # A aula de fixture sem transcrição nem material não vira documento.
    assert_not Knowledge::Document.exists?(lesson_id: catalog_lessons(:third).id)
    assert_match "documentos: #{Knowledge::Document.count}", run_task("knowledge:stats")
  end
end
