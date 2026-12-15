require "test_helper"

class AssistantJavascriptTest < ActionDispatch::IntegrationTest
  setup do
    @original_lookup = Assistant.lesson_lookup
    Assistant.lesson_lookup = ->(_id) { Assistant::LessonInfo.new(id: 7, course_id: 1, title: "Aula", url: "/aula") }
  end

  teardown { Assistant.lesson_lookup = @original_lookup }

  test "o importmap do app inclui o controller Stimulus do módulo" do
    get "/assistant/lessons/7/conversation"

    assert_select "script[type='importmap']" do |tags|
      assert_match "controllers/assistant/chat_controller", tags.first.text
    end
  end

  test "o controller do módulo é servido como asset" do
    get "/assistant/lessons/7/conversation"
    path = css_select("script[type='importmap']").first.text[%r{"controllers/assistant/chat_controller":\s*"([^"]+)"}, 1]

    get path
    assert_response :success
    assert_match "class extends Controller", response.body
  end
end
