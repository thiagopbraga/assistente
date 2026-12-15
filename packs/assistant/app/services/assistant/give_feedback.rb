module Assistant
  # Caso de uso: o aluno diz se uma resposta foi útil. Pode mudar de ideia (o último voto vale).
  class GiveFeedback
    class NotAllowed < StandardError; end

    def initialize(conversation:, message_id:, helpful:)
      @conversation = conversation
      @message_id = message_id
      @helpful = ActiveModel::Type::Boolean.new.cast(helpful)
    end

    def call
      # Só respostas da própria conversa (find levanta RecordNotFound para as dos outros).
      message = @conversation.messages.assistant.find(@message_id)
      raise NotAllowed, "só respostas prontas recebem voto" unless message.answered? || message.not_found?

      message.update!(helpful: @helpful)
      Shared::EventBus.publish(
        "assistant.feedback_given",
        message_id: message.id, lesson_id: @conversation.lesson_id, student_id: @conversation.student_id, helpful: @helpful
      )
      message
    end
  end
end
