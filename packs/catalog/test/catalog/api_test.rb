require "test_helper"
require "minitest/mock"

class CatalogApiTest < ActiveSupport::TestCase
  setup do
    @course = Catalog::Course.create!(title: "Curso de teste")
    @second = @course.lessons.create!(title: "Segunda", position: 2)
    @first = @course.lessons.create!(title: "Primeira", position: 1)
    @subscribers = []
  end

  teardown { @subscribers.each { |subscriber| Shared::EventBus.unsubscribe(subscriber) } }

  test "find_lesson devolve um LessonSummary, não um model" do
    summary = Catalog.find_lesson(@first.id)

    assert_instance_of Catalog::LessonSummary, summary
    assert_equal [ @first.id, @course.id, "Primeira", 1 ], [ summary.id, summary.course_id, summary.title, summary.position ]
  end

  test "find_lesson devolve nil quando a aula não existe" do
    assert_nil Catalog.find_lesson(0)
  end

  test "lessons_for_course devolve as aulas em ordem" do
    assert_equal [ "Primeira", "Segunda" ], Catalog.lessons_for_course(@course.id).map(&:title)
  end

  test "complete_lesson conclui uma vez e publica o evento só na primeira" do
    events = []
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| events << payload }

    assert Catalog.complete_lesson(lesson_id: @first.id, student_id: "aluno-1")
    assert_not Catalog.complete_lesson(lesson_id: @first.id, student_id: "aluno-1")

    assert_equal 1, events.size
    assert_equal({ lesson_id: @first.id, student_id: "aluno-1" }, events.first.slice(:lesson_id, :student_id))
  end

  test "complete_lesson de aula inexistente devolve false e não publica evento" do
    events = []
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| events << payload }

    assert_not Catalog.complete_lesson(lesson_id: 0, student_id: "aluno-1")
    assert_empty events
  end

  test "complete_lesson devolve false sem evento quando o índice único barra uma conclusão simultânea" do
    events = []
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| events << payload }
    racing = Object.new
    def racing.save = raise(ActiveRecord::RecordNotUnique, "duplicate key")

    Catalog::LessonCompletion.stub(:new, racing) do
      assert_not Catalog.complete_lesson(lesson_id: @first.id, student_id: "aluno-1")
    end
    assert_empty events
  end

  test "completed? responde por aluno" do
    Catalog.complete_lesson(lesson_id: @first.id, student_id: "aluno-1")

    assert Catalog.completed?(lesson_id: @first.id, student_id: "aluno-1")
    assert_not Catalog.completed?(lesson_id: @first.id, student_id: "aluno-2")
    assert_not Catalog.completed?(lesson_id: @second.id, student_id: "aluno-1")
  end
end
