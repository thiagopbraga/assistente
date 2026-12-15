require "test_helper"

class AssistantModelsTest < ActiveSupport::TestCase
  test "uma conversa por aluno e por aula" do
    first = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    again = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    other_student = Assistant::Conversation.for(student_id: "aluno-2", lesson_id: 10)
    other_lesson = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 11)

    assert_equal first, again
    assert_equal 3, [ first, other_student, other_lesson ].uniq.size
  end

  test "o banco também garante a unicidade da conversa" do
    Assistant::Conversation.create!(student_id: "aluno-1", lesson_id: 10)

    assert_raises(ActiveRecord::RecordNotUnique) do
      Assistant::Conversation.new(student_id: "aluno-1", lesson_id: 10).save!(validate: false)
    end
  end

  test "as mensagens vêm na ordem em que foram criadas" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    conversation.messages.create!(role: :user, content: "primeira")
    conversation.messages.create!(role: :assistant, content: "segunda", status: :answered)

    assert_equal %w[primeira segunda], conversation.messages.map(&:content)
    assert_predicate conversation.messages.first, :user?
  end

  test "a mensagem precisa de texto, com tamanho máximo" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)

    assert_not conversation.messages.build(role: :user, content: " ").valid?
    assert_not conversation.messages.build(role: :user, content: "a" * 1001).valid?
    assert conversation.messages.build(role: :user, content: "a" * 1000).valid?
  end

  test "a resposta do assistente pode passar do limite da pergunta" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)

    assert conversation.messages.create!(role: :assistant, content: "a" * 1500, status: :answered).persisted?
    assert_raises(ActiveRecord::StatementInvalid) do
      Assistant::Message.insert_all!([ { conversation_id: conversation.id, role: "user", content: "a" * 1001 } ])
    end
  end

  test "o papel da mensagem só pode ser user ou assistant" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)

    assert_not conversation.messages.build(role: "robot", content: "oi").valid?
  end

  test "o banco também recusa um papel desconhecido" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)

    assert_raises(ActiveRecord::StatementInvalid) do
      Assistant::Message.insert_all!([ { conversation_id: conversation.id, role: "robot", content: "oi" } ])
    end
  end

  test "o banco também recusa um texto maior que o limite" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)

    assert_raises(ActiveRecord::StatementInvalid) do
      Assistant::Message.insert_all!([ { conversation_id: conversation.id, role: "user", content: "a" * 1001 } ])
    end
  end

  test "o texto da mensagem é gravado sem espaços nas pontas" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)

    assert_equal "oi", conversation.messages.create!(role: :user, content: "  oi \n").content
  end

  test "apagar a conversa apaga as mensagens" do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    conversation.messages.create!(role: :user, content: "oi")

    assert_difference -> { Assistant::Message.count }, -1 do
      conversation.destroy
    end
  end
end
