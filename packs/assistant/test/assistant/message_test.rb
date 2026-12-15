require "test_helper"

class MessageTest < ActiveSupport::TestCase
  setup do
    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
  end

  def pending_message
    @conversation.messages.create!(role: :assistant, content: "", status: :pending)
  end

  test "a pergunta do aluno não pode ser vazia, mas a resposta nasce vazia (pendente)" do
    assert_not @conversation.messages.build(role: :user, content: " ").valid?
    assert_predicate pending_message, :persisted?
  end

  test "só a resposta tem status; a pergunta do aluno, não" do
    assert_not @conversation.messages.build(role: :assistant, content: "").valid?
    assert_not @conversation.messages.build(role: :user, content: "Oi", status: :answered).valid?
    assert_raises(ActiveRecord::StatementInvalid) do
      Assistant::Message.insert_all!([ { conversation_id: @conversation.id, role: "assistant", content: "" } ])
    end
  end

  test "o banco recusa um status desconhecido" do
    assert_not @conversation.messages.build(role: :assistant, content: "", status: "lost").valid?
    assert_raises(ActiveRecord::StatementInvalid) do
      Assistant::Message.insert_all!([ { conversation_id: @conversation.id, role: "assistant", content: "", status: "lost" } ])
    end
  end

  test "pending e streaming são 'em andamento'; o resto, não" do
    message = pending_message

    assert_predicate message, :generating?
    message.status = :streaming
    assert_predicate message, :generating?
    message.status = :answered
    assert_not message.generating?
  end

  test "uma resposta em andamento por mais tempo que o limite está expirada" do
    message = pending_message
    assert_not message.expired?

    message.created_at = (Assistant.answer_timeout + 1).seconds.ago
    assert_predicate message, :expired?

    message.status = :answered
    assert_not message.expired?
  end

  test "finish_with! grava o texto, o status e as fontes" do
    message = pending_message
    source = Assistant::Passage.new(lesson_id: 3, lesson_title: "Rotas", start_seconds: 75, content: "Trecho", score: 0.9)

    message.finish_with!(Assistant::Answer.new(text: "Pronto [1].", sources: [ source ], status: :answered))

    message.reload
    assert_predicate message, :answered?
    assert_equal "Pronto [1].", message.content
    assert_equal [ "Rotas · 01:15" ], message.sources.map(&:label)
  end
end
