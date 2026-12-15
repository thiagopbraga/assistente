require "test_helper"

class CatalogContentEventsTest < ActiveSupport::TestCase
  setup do
    @events = []
    @subscriber = Shared::EventBus.subscribe("catalog.lesson.content_changed") { |payload| @events << payload[:lesson_id] }
    @course = Catalog::Course.create!(title: "Curso de eventos")
    @lesson = @course.lessons.create!(title: "Aula", position: 1, transcript: "[00:01] Texto.")
    @events.clear # ignora o evento da criação
  end

  teardown { Shared::EventBus.unsubscribe(@subscriber) }

  test "criar uma aula publica o evento" do
    lesson = @course.lessons.create!(title: "Outra", position: 2)

    assert_equal [ lesson.id ], @events
  end

  test "mudar a transcrição ou o título publica o evento" do
    @lesson.update!(transcript: "[00:01] Texto novo.")
    @lesson.update!(title: "Título novo")

    assert_equal [ @lesson.id, @lesson.id ], @events
  end

  test "mudar algo que não é conteúdo não publica nada" do
    @lesson.update!(position: 5)
    @lesson.update!(title: @lesson.title)

    assert_empty @events
  end

  test "criar, mudar e apagar um material publica o evento da aula" do
    material = @lesson.materials.create!(title: "Resumo", body: "texto")
    material.update!(body: "texto novo")
    material.destroy

    assert_equal [ @lesson.id ] * 3, @events
  end

  test "salvar um material sem mudanças não publica nada" do
    material = @lesson.materials.create!(title: "Resumo", body: "texto")
    @events.clear

    material.update!(body: "texto")

    assert_empty @events
  end

  test "mover um material de aula avisa as duas aulas" do
    other = @course.lessons.create!(title: "Outra", position: 2)
    material = @lesson.materials.create!(title: "Resumo", body: "texto")
    @events.clear

    material.update!(lesson: other)

    assert_equal [ other.id, @lesson.id ], @events
  end

  test "apagar a aula publica o evento" do
    @lesson.destroy

    assert_includes @events, @lesson.id
  end

  test "lesson_content junta a transcrição e os materiais" do
    @lesson.materials.create!(title: "Resumo", body: "Corpo do resumo")

    content = Catalog.lesson_content(@lesson.id)

    assert_equal [ @lesson.id, @course.id, "Aula" ], [ content.lesson_id, content.course_id, content.title ]
    assert_equal "[00:01] Texto.\n\nMaterial: Resumo\nCorpo do resumo", content.text
  end

  test "lesson_content devolve nil para aula inexistente" do
    assert_nil Catalog.lesson_content(0)
  end

  test "lesson_ids lista todas as aulas, em ordem de id" do
    other = @course.lessons.create!(title: "Outra", position: 2)
    ids = Catalog.lesson_ids

    assert_equal Catalog::Lesson.count, ids.size
    assert_equal ids.sort, ids
    assert_equal [ @lesson.id, other.id ], ids.last(2)
  end
end
