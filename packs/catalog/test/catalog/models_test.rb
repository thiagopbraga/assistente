require "test_helper"
require "minitest/mock"

class CatalogModelsTest < ActiveSupport::TestCase
  setup do
    @course = catalog_courses(:basics)
    @first = catalog_lessons(:first)
    @second = catalog_lessons(:second)
    @third = catalog_lessons(:third)
    @subscribers = []
  end

  teardown { @subscribers.each { |subscriber| Shared::EventBus.unsubscribe(subscriber) } }

  def capture_completed_events
    [].tap { |events| @subscribers << Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| events << payload } }
  end

  test "as aulas do curso vêm ordenadas por posição" do
    assert_equal [ @first, @second, @third ], @course.lessons.to_a
  end

  test "a posição precisa ser positiva e única dentro do curso" do
    assert_not @course.lessons.build(title: "Repetida", position: 1).valid?
    assert_not @course.lessons.build(title: "Zero", position: 0).valid?
    assert catalog_courses(:other).lessons.build(title: "Primeira", position: 1).valid?
  end

  test "o banco também recusa posição zero" do
    assert_raises(ActiveRecord::StatementInvalid) { @first.update_column(:position, 0) }
  end

  test "previous e next andam pela posição dentro do curso" do
    assert_nil @first.previous
    assert_equal @second, @first.next
    assert_equal @first, @second.previous
    assert_equal @third, @second.next
    assert_nil @third.next
  end

  test "transcript_lines entende a marcação de tempo e ignora linhas sem ela" do
    lines = @first.transcript_lines

    assert_equal 2, lines.size
    assert_equal "00:05", lines.first.timestamp
    assert_equal 5, lines.first.seconds
    assert_equal "Olá, turma.", lines.first.text
    assert_equal 125, lines.last.seconds
  end

  test "o material aceita só os tipos conhecidos" do
    assert catalog_materials(:summary).markdown?
    assert_not @first.materials.build(title: "X", body: "y", kind: "pdf").valid?
    assert_raises(ActiveRecord::StatementInvalid) { catalog_materials(:summary).update_column(:kind, "pdf") }
  end

  test "complete conclui uma vez por aluno e publica o evento só na primeira" do
    events = capture_completed_events

    assert @first.complete(student_id: "aluno-1")
    assert_not @first.complete(student_id: "aluno-1")
    assert @first.complete(student_id: "aluno-2")

    assert_equal [ "aluno-1", "aluno-2" ], events.map { |event| event[:student_id] }
    assert_equal [ @first.id ], events.map { |event| event[:lesson_id] }.uniq
  end

  test "complete devolve false sem evento quando o índice único barra uma conclusão simultânea" do
    events = capture_completed_events

    @first.completions.stub(:create, ->(**) { raise ActiveRecord::RecordNotUnique, "duplicate key" }) do
      assert_not @first.complete(student_id: "aluno-1")
    end
    assert_empty events
  end

  test "completed_by? e completed_lesson_ids_for respondem por aluno" do
    @first.complete(student_id: "aluno-1")

    assert @first.completed_by?("aluno-1")
    assert_not @first.completed_by?("aluno-2")
    assert_equal [ @first.id ], @course.completed_lesson_ids_for("aluno-1")
    assert_empty @course.completed_lesson_ids_for("aluno-2")
  end

  test "apagar o curso apaga aulas, materiais e conclusões" do
    @first.complete(student_id: "aluno-1")

    assert_difference -> { Catalog::Lesson.count + Catalog::Material.count + Catalog::LessonCompletion.count }, -5 do
      @course.destroy
    end
  end
end
