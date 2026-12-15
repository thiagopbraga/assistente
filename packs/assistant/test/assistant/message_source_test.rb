require "test_helper"

class MessageSourceTest < ActiveSupport::TestCase
  setup do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 1)
    @message = conversation.messages.create!(role: :assistant, content: "Resposta", status: :answered)
  end

  def source(**attributes)
    @message.sources.build({ position: 0, lesson_id: 1, lesson_title: "Rotas", content: "Trecho" }.merge(attributes))
  end

  test "o rótulo mostra a aula e o tempo em minutos e segundos" do
    assert_equal "Rotas · 04:12", source(start_seconds: 252).label
    assert_equal "Rotas · 00:05", source(start_seconds: 5).label
  end

  test "sem tempo, o rótulo é só o título da aula" do
    assert_equal "Rotas", source(start_seconds: nil).label
  end

  test "as fontes saem junto com a mensagem e vêm na ordem" do
    source(position: 1, lesson_title: "B").save!
    source(position: 0, lesson_title: "A").save!

    assert_equal %w[A B], @message.reload.sources.map(&:lesson_title)
    assert_difference -> { Assistant::MessageSource.count }, -2 do
      @message.destroy
    end
  end

  test "cite guarda a cópia dos trechos, na ordem, com o link da aula de agora" do
    original = Assistant.lesson_lookup
    Assistant.lesson_lookup = ->(lesson_id) { Assistant::LessonInfo.new(id: 1, course_id: 1, title: "Rotas", url: "/rotas") if lesson_id == 1 }
    passages = [
      Assistant::Passage.new(lesson_id: 1, lesson_title: "Rotas", start_seconds: 82, content: "Trecho A", score: 0.9),
      Assistant::Passage.new(lesson_id: 2, lesson_title: "Aula apagada", start_seconds: nil, content: "Trecho B", score: 0.8)
    ]

    @message.cite(passages)

    sources = @message.reload.sources
    assert_equal [ [ 0, "Rotas · 01:22", "/rotas" ], [ 1, "Aula apagada", nil ] ], sources.map { |s| [ s.position, s.label, s.lesson_url ] }
  ensure
    Assistant.lesson_lookup = original
  end
end
