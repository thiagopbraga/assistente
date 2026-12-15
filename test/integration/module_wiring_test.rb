require "test_helper"
require "minitest/mock"

# Testes de ponta a ponta da "fiação": o app liga catalog e assistant sem que
# um conheça o outro.
class ModuleWiringTest < ActionDispatch::IntegrationTest
  setup do
    @course = catalog_courses(:basics)
    @lesson = catalog_lessons(:first)
  end

  test "a página da aula ganha o botão para o assistente" do
    get "/catalog/courses/#{@course.id}/lessons/#{@lesson.id}"

    assert_select "a[href='/assistant/lessons/#{@lesson.id}/conversation']", "Perguntar ao assistente"
  end

  test "o chat mostra o título da aula e volta para a página dela" do
    get "/assistant/lessons/#{@lesson.id}/conversation"

    assert_response :success
    assert_select "h1", /Primeira aula/
    assert_select "a[href='/catalog/courses/#{@course.id}/lessons/#{@lesson.id}']", "← Voltar para a aula"
  end

  test "perguntar sobre uma aula do catálogo funciona de ponta a ponta" do
    get "/catalog/courses/#{@course.id}/lessons/#{@lesson.id}"
    get "/assistant/lessons/#{@lesson.id}/conversation"
    fake_vector = ->(_text, kind: :document) { Array.new(Knowledge::EMBEDDING_DIMENSIONS, 0.0) }
    Knowledge::Embedder.stub(:embed, fake_vector) do
      post "/assistant/lessons/#{@lesson.id}/conversation/messages", params: { message: { content: "Oi" } }, as: :turbo_stream
    end

    assert_response :success
    assert_equal 2, Assistant::Conversation.find_by!(lesson_id: @lesson.id).messages.count
  end

  test "aula que não existe no catálogo devolve 404 no chat" do
    get "/assistant/lessons/0/conversation"

    assert_response :not_found
  end
end
