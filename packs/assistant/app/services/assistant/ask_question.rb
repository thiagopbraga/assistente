module Assistant
  # Caso de uso: o aluno faz uma pergunta e o assistente responde.
  class AskQuestion
    Result = Data.define(:user_message, :assistant_message) do
      def success? = assistant_message.present?
    end

    def initialize(conversation:, content:, answerer: EchoAnswerer)
      @conversation = conversation
      @content = content.to_s.strip
      @answerer = answerer
    end

    def call
      user_message = @conversation.messages.build(role: :user, content: @content)
      return Result.new(user_message: user_message, assistant_message: nil) unless user_message.save

      Shared::EventBus.publish(
        "assistant.question_asked",
        conversation_id: @conversation.id, lesson_id: @conversation.lesson_id, student_id: @conversation.student_id
      )

      assistant_message = @conversation.messages.create!(role: :assistant, content: @answerer.call(@content))
      Result.new(user_message: user_message, assistant_message: assistant_message)
    end
  end
end
