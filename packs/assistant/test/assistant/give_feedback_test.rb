require "test_helper"

class GiveFeedbackTest < ActiveSupport::TestCase
  setup do
    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    @answer = @conversation.messages.create!(role: :assistant, content: "Resposta", status: :answered)
    @events = []
    @subscriber = Shared::EventBus.subscribe("assistant.feedback_given") { |payload| @events << payload }
  end

  teardown { Shared::EventBus.unsubscribe(@subscriber) }

  def vote(helpful, conversation: @conversation, message: @answer)
    Assistant::GiveFeedback.new(conversation: conversation, message_id: message.id, helpful: helpful).call
  end

  test "grava o voto e publica o evento" do
    vote("false")

    assert_equal false, @answer.reload.helpful
    assert_equal [ { message_id: @answer.id, lesson_id: 10, student_id: "aluno-1", helpful: false } ], @events
  end

  test "o aluno pode mudar de ideia: o último voto vale" do
    vote("true")
    vote("false")

    assert_equal false, @answer.reload.helpful
    assert_equal [ true, false ], @events.map { |event| event[:helpful] }
  end

  test "não dá para votar na resposta de outra conversa" do
    other = Assistant::Conversation.for(student_id: "aluno-2", lesson_id: 10)

    assert_raises(ActiveRecord::RecordNotFound) { vote("true", conversation: other) }
    assert_empty @events
  end

  test "não dá para votar numa resposta que ainda está sendo gerada" do
    pending = @conversation.messages.create!(role: :assistant, content: "", status: :pending)

    assert_raises(Assistant::GiveFeedback::NotAllowed) { vote("true", message: pending) }
  end
end
