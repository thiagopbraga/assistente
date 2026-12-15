require "test_helper"

class MessageSourceTest < ActiveSupport::TestCase
  setup do
    conversation = Assistant::Conversation.for(student_id: "aluno-1", lesson_id: 1)
    @message = conversation.messages.create!(role: :assistant, content: "Resposta")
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
end
