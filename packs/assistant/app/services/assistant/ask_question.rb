module Assistant
  # Caso de uso: o aluno faz uma pergunta. Grava a pergunta, deixa uma resposta "pendente"
  # no lugar e enfileira a geração dela (Message#answer_later). Não espera o modelo.
  class AskQuestion
    Result = Data.define(:user_message, :assistant_message) do
      def success? = assistant_message.present?
    end

    def initialize(conversation:, content:)
      @conversation = conversation
      @content = content.to_s
    end

    def call
      user_message = @conversation.messages.build(role: :user, content: @content)

      # A pergunta e a resposta pendente entram juntas, ou nenhuma entra.
      assistant_message = Message.transaction do
        @conversation.messages.create!(role: :assistant, content: "", status: :pending) if user_message.save
      end
      return Result.new(user_message:, assistant_message: nil) unless assistant_message

      Shared::EventBus.publish(
        "assistant.question_asked",
        conversation_id: @conversation.id, lesson_id: @conversation.lesson_id, student_id: @conversation.student_id
      )

      assistant_message.answer_later(user_message.content)
      Result.new(user_message:, assistant_message:)
    end
  end
end
