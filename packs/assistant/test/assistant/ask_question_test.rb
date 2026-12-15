require "test_helper"

class AskQuestionTest < ActiveSupport::TestCase
  setup do
    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    @events = []
    @subscriber = Shared::EventBus.subscribe("assistant.question_asked") { |payload| @events << payload }
  end

  teardown { Shared::EventBus.unsubscribe(@subscriber) }

  test "grava a pergunta, responde e publica o evento" do
    result = Assistant::AskQuestion.new(conversation: @conversation, content: "  O que é uma view?  ").call

    assert_predicate result, :success?
    assert_equal "O que é uma view?", result.user_message.content
    assert_predicate result.assistant_message, :assistant?
    assert_equal 2, @conversation.messages.count

    assert_equal 1, @events.size
    assert_equal({ conversation_id: @conversation.id, lesson_id: 10, student_id: "aluno-1" }, @events.first.slice(:conversation_id, :lesson_id, :student_id))
  end

  test "pergunta em branco não grava nada e não publica evento" do
    result = Assistant::AskQuestion.new(conversation: @conversation, content: "   ").call

    assert_not result.success?
    assert_includes result.user_message.errors[:content], "Escreva uma pergunta antes de enviar."
    assert_equal 0, @conversation.messages.count
    assert_empty @events
  end

  test "quem responde pode ser trocado" do
    answerer = ->(question) { "Resposta para: #{question}" }

    result = Assistant::AskQuestion.new(conversation: @conversation, content: "oi", answerer: answerer).call

    assert_equal "Resposta para: oi", result.assistant_message.content
  end

  test "o eco repete a pergunta" do
    assert_match "O que é Rails?", Assistant::EchoAnswerer.call("O que é Rails?")
  end
end
