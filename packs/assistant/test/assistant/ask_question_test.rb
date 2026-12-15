require "test_helper"

class AskQuestionTest < ActiveSupport::TestCase
  Lesson = Data.define(:id, :course_id, :title, :url)

  setup do
    @conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 10)
    @lesson = Lesson.new(id: 10, course_id: 1, title: "Aula", url: "/aula")
    @events = []
    @subscriber = Shared::EventBus.subscribe("assistant.question_asked") { |payload| @events << payload }
    @source = Assistant::Passage.new(lesson_id: 3, lesson_title: "Rotas", start_seconds: 75, content: "Trecho citado", score: 0.9)
  end

  teardown { Shared::EventBus.unsubscribe(@subscriber) }

  def answerer_with(text, sources: [], status: :answered)
    ->(question:, lesson:) { Assistant::AnswerBuilder::Answer.new(text: "#{text} (#{question} / #{lesson.id})", sources: sources, status: status) }
  end

  def ask(content, answerer: answerer_with("Resposta"))
    Assistant::AskQuestion.new(conversation: @conversation, content: content, lesson: @lesson, answerer: answerer).call
  end

  test "grava a pergunta, a resposta e publica o evento" do
    result = ask("  O que é uma view?  ")

    assert_predicate result, :success?
    assert_equal "O que é uma view?", result.user_message.content
    assert_predicate result.assistant_message, :assistant?
    assert_equal "Resposta (O que é uma view? / 10)", result.assistant_message.content
    assert_equal 2, @conversation.messages.count

    assert_equal 1, @events.size
    assert_equal({ conversation_id: @conversation.id, lesson_id: 10, student_id: "aluno-1" }, @events.first.slice(:conversation_id, :lesson_id, :student_id))
  end

  test "guarda uma cópia das fontes junto com a resposta" do
    result = ask("Pergunta", answerer: answerer_with("Com fonte [1]", sources: [ @source ]))

    source = result.assistant_message.sources.first
    assert_equal [ 3, "Rotas", 75, "Trecho citado" ], [ source.lesson_id, source.lesson_title, source.start_seconds, source.content ]
    assert_equal "Rotas · 01:15", source.label
  end

  test "pergunta em branco não chama quem responde, não grava nada e não publica evento" do
    explode = ->(**) { raise "não devia responder" }

    result = ask("   ", answerer: explode)

    assert_not result.success?
    assert_includes result.user_message.errors[:content], "Escreva uma pergunta antes de enviar."
    assert_equal 0, @conversation.messages.count
    assert_empty @events
  end
end
