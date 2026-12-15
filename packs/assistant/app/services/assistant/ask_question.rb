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

      if user_message.valid?
        # A pergunta e a resposta pendente entram juntas, ou nenhuma entra.
        assistant_message = Message.transaction do
          user_message.save!
          @conversation.messages.create!(role: :assistant, content: "", status: :pending, question: user_message)
        end

        Shared::EventBus.publish(
          "assistant.question_asked",
          conversation_id: @conversation.id, lesson_id: @conversation.lesson_id, student_id: @conversation.student_id
        )

        # A fila mora em outro banco: se o enfileiramento falhar depois do commit, a resposta fica
        # pendente. Não se perde em silêncio: depois de Assistant.answer_timeout, a tela troca o
        # "Pensando…" por "Demorou mais do que o esperado" (Message#expired?).
        assistant_message.answer_later
        Result.new(user_message:, assistant_message:)
      else
        Result.new(user_message:, assistant_message: nil)
      end
    end
  end
end
