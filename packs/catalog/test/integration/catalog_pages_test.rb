require "test_helper"
require "minitest/mock"

class CatalogPagesTest < ActionDispatch::IntegrationTest
  setup do
    @course = catalog_courses(:basics)
    @first = catalog_lessons(:first)
    @subscribers = []
  end

  teardown { @subscribers.each { |subscriber| Shared::EventBus.unsubscribe(subscriber) } }

  test "a página inicial leva ao catálogo" do
    get "/"
    assert_redirected_to "/catalog"
  end

  test "a lista de cursos mostra o curso e a contagem de aulas" do
    get "/catalog/courses"

    assert_response :success
    assert_select "h2", "Curso de teste"
    assert_match "3 aulas", response.body
  end

  test "a página do curso lista as aulas em ordem" do
    get "/catalog/courses/#{@course.id}"

    assert_response :success
    assert_select "ol li", 3
    assert_select "ol li:first-child", /Primeira aula/
  end

  test "a página da aula mostra a transcrição com âncoras de tempo e os materiais" do
    get "/catalog/courses/#{@course.id}/lessons/#{@first.id}"

    assert_response :success
    assert_select "h1", "Primeira aula"
    assert_select "li#t5", /Olá, turma/
    assert_select "li#t125", /Segundo trecho/
    assert_select "article h3", "Resumo"
    assert_select "a", /Segunda aula/
  end

  test "não abre uma aula pelo curso errado" do
    get "/catalog/courses/#{catalog_courses(:other).id}/lessons/#{@first.id}"

    assert_response :not_found
  end

  test "o cookie do aluno é criado na primeira visita e se mantém" do
    get "/catalog/courses/#{@course.id}"
    first_cookie = cookies[:student_id]
    get "/catalog/courses/#{@course.id}"

    assert first_cookie.present?
    assert_equal first_cookie, cookies[:student_id]
  end

  test "marcar como concluída registra a conclusão, publica o evento e mostra na tela" do
    events = []
    @subscribers << Shared::EventBus.subscribe("catalog.lesson.completed") { |payload| events << payload }

    post "/catalog/courses/#{@course.id}/lessons/#{@first.id}/completion"
    assert_redirected_to "/catalog/courses/#{@course.id}/lessons/#{@first.id}"
    follow_redirect!

    assert_match "Aula concluída", response.body
    assert_equal 1, events.size
    assert_equal 1, Catalog::LessonCompletion.count

    get "/catalog/courses/#{@course.id}"
    assert_match "1 de 3 aulas concluídas", response.body
  end

  test "outro aluno não vê a aula como concluída" do
    post "/catalog/courses/#{@course.id}/lessons/#{@first.id}/completion"

    reset! # novo navegador, sem o cookie do aluno anterior
    get "/catalog/courses/#{@course.id}/lessons/#{@first.id}"

    assert_match "Marcar como concluída", response.body
  end

  test "as ações registradas por outros módulos aparecem na página da aula" do
    action = ->(lesson) { { label: "Ação de teste #{lesson.id}", url: "/qualquer/coisa" } }

    Catalog.stub(:lesson_actions, [ action ]) do
      get "/catalog/courses/#{@course.id}/lessons/#{@first.id}"
    end

    assert_select "a[href='/qualquer/coisa']", "Ação de teste #{@first.id}"
  end
end
