require "test_helper"

class AskQuestionTest < ActiveJob::TestCase
  setup do
    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    @events = []
    @subscriber = Shared::EventBus.subscribe("assistant.question_asked") { |payload| @events << payload }
  end

  teardown { Shared::EventBus.unsubscribe(@subscriber) }

  def ask(content)
    Assistant::AskQuestion.new(conversation: @conversation, content: content).call
  end

  test "grava a pergunta, deixa a resposta pendente e publica o evento" do
    result = ask("  O que é uma view?  ")

    assert_predicate result, :success?
    assert_equal "O que é uma view?", result.user_message.content
    assert_predicate result.assistant_message, :assistant?
    assert_predicate result.assistant_message, :pending?
    assert_equal "", result.assistant_message.content
    assert_equal result.user_message, result.assistant_message.question
    assert_nil result.user_message.status
    assert_equal 2, @conversation.messages.count

    assert_equal 1, @events.size
    assert_equal({ conversation_id: @conversation.id, lesson_id: 10, student_id: "aluno-1" }, @events.first.slice(:conversation_id, :lesson_id, :student_id))
  end

  test "enfileira a geração da resposta, sem esperar o modelo" do
    result = nil

    assert_enqueued_with(job: Assistant::GenerateAnswerJob, queue: "assistant") do
      result = ask("Pergunta")
    end

    assert_equal [ result.assistant_message.id ], enqueued_jobs.last["arguments"] # o texto da pergunta não vai para a fila
  end

  test "pergunta em branco não grava nada, não enfileira e não publica evento" do
    assert_no_enqueued_jobs do
      result = ask("   ")

      assert_not result.success?
      assert_includes result.user_message.errors[:content], "Escreva uma pergunta antes de enviar."
    end

    assert_equal 0, @conversation.messages.count
    assert_empty @events
  end
end
