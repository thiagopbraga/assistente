require "test_helper"

class CatalogModelsTest < ActiveSupport::TestCase
  def create_course(title: "Curso de teste")
    Catalog::Course.create!(title: title)
  end

  test "o curso exige título único" do
    create_course
    assert_not Catalog::Course.new(title: "").valid?
    assert_not Catalog::Course.new(title: "Curso de teste").valid?
  end

  test "as tabelas têm o prefixo do módulo" do
    assert_equal "catalog_courses", Catalog::Course.table_name
    assert_equal "catalog_lessons", Catalog::Lesson.table_name
    assert_equal "catalog_materials", Catalog::Material.table_name
    assert_equal "catalog_lesson_completions", Catalog::LessonCompletion.table_name
  end

  test "as aulas do curso vêm ordenadas por posição" do
    course = create_course
    course.lessons.create!(title: "Segunda", position: 2)
    course.lessons.create!(title: "Primeira", position: 1)

    assert_equal %w[Primeira Segunda], course.lessons.reload.map(&:title)
  end

  test "a posição precisa ser positiva e única dentro do curso" do
    course = create_course
    course.lessons.create!(title: "Primeira", position: 1)

    assert_not course.lessons.build(title: "Repetida", position: 1).valid?
    assert_not course.lessons.build(title: "Zero", position: 0).valid?
    assert create_course(title: "Outro").lessons.build(title: "Primeira", position: 1).valid?
  end

  test "transcript_lines entende a marcação de tempo e ignora linhas sem ela" do
    lesson = create_course.lessons.create!(
      title: "Aula",
      position: 1,
      transcript: "Introdução sem tempo\n[00:05] Olá, pessoal.\n[02:30] Segunda parte.\n"
    )

    lines = lesson.transcript_lines

    assert_equal 2, lines.size
    assert_equal "00:05", lines.first.timestamp
    assert_equal 5, lines.first.seconds
    assert_equal "Olá, pessoal.", lines.first.text
    assert_equal 150, lines.last.seconds
  end

  test "o material aceita só os tipos conhecidos" do
    lesson = create_course.lessons.create!(title: "Aula", position: 1)

    material = lesson.materials.create!(title: "Resumo", body: "# Título")
    assert material.markdown?
    assert_not lesson.materials.build(title: "X", body: "y", kind: "pdf").valid?
  end

  test "um aluno só conclui a mesma aula uma vez" do
    lesson = create_course.lessons.create!(title: "Aula", position: 1)

    first = Catalog::LessonCompletion.create!(lesson: lesson, student_id: "aluno-1")
    assert_not_nil first.completed_at
    assert_not Catalog::LessonCompletion.new(lesson: lesson, student_id: "aluno-1").valid?
    assert Catalog::LessonCompletion.new(lesson: lesson, student_id: "aluno-2").valid?
  end

  test "apagar o curso apaga aulas, materiais e conclusões" do
    course = create_course
    lesson = course.lessons.create!(title: "Aula", position: 1)
    lesson.materials.create!(title: "Resumo", body: "texto")
    Catalog::LessonCompletion.create!(lesson: lesson, student_id: "aluno-1")

    assert_difference -> { Catalog::Lesson.count + Catalog::Material.count + Catalog::LessonCompletion.count }, -3 do
      course.destroy
    end
  end
end
