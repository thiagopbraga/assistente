require "test_helper"

class VotableTest < ActiveSupport::TestCase
  setup do
    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    @answer = @conversation.messages.create!(role: :assistant, content: "Resposta", status: :answered)
    @events = []
    @subscriber = Shared::EventBus.subscribe("assistant.feedback_given") { |payload| @events << payload }
  end

  teardown { Shared::EventBus.unsubscribe(@subscriber) }

  test "grava o voto e publica o evento" do
    assert @answer.rate(helpful: "false")

    assert_equal false, @answer.reload.feedback.helpful
    assert_equal [ { message_id: @answer.id, lesson_id: 10, student_id: "aluno-1", helpful: false } ], @events
  end

  test "o aluno pode mudar de ideia: o último voto vale, num registro só" do
    @answer.rate(helpful: "true")
    @answer.rate(helpful: "false")

    assert_equal 1, Assistant::Feedback.where(message: @answer).count
    assert_equal false, @answer.reload.feedback.helpful
    assert_equal [ true, false ], @events.map { |event| event[:helpful] }
  end

  test "voto sem útil/não útil não grava nem publica" do
    assert_not @answer.rate(helpful: "")

    assert_nil @answer.reload.feedback
    assert_empty @events
  end

  test "o banco garante um voto por resposta" do
    @answer.rate(helpful: true)

    assert_raises(ActiveRecord::RecordNotUnique) { Assistant::Feedback.create!(message: @answer, helpful: false) }
  end

  test "só respostas prontas recebem voto" do
    question = @conversation.messages.create!(role: :user, content: "Oi")
    pending = @conversation.messages.create!(role: :assistant, content: "", status: :pending)
    not_found = @conversation.messages.create!(role: :assistant, content: "Não encontrei", status: :not_found)

    assert_equal [ true, false, false, true ], [ @answer, question, pending, not_found ].map(&:votable?)
  end
end
