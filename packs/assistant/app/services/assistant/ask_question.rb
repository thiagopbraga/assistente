module Assistant
  # Caso de uso: o aluno faz uma pergunta e o assistente responde.
  class AskQuestion
    Result = Data.define(:user_message, :assistant_message) do
      def success? = assistant_message.present?
    end

    # answerer: qualquer objeto com call(question:, lesson:) que devolva um Assistant::Answer.
    def initialize(conversation:, content:, lesson:, answerer: Answer.method(:for))
      @conversation = conversation
      @content = content.to_s
      @lesson = lesson
      @answerer = answerer
    end

    def call
      user_message = @conversation.messages.build(role: :user, content: @content)
      return Result.new(user_message: user_message, assistant_message: nil) unless user_message.save

      Shared::EventBus.publish(
        "assistant.question_asked",
        conversation_id: @conversation.id, lesson_id: @conversation.lesson_id, student_id: @conversation.student_id
      )

      answer = @answerer.call(question: user_message.content, lesson: @lesson)
      Result.new(user_message: user_message, assistant_message: save(answer))
    end

    private
      # A resposta e as fontes entram juntas, ou nenhuma entra.
      def save(answer)
        Message.transaction do
          @conversation.messages.create!(role: :assistant, content: answer.text).tap do |message|
            message.cite(answer.sources)
          end
        end
      end
  end
end
