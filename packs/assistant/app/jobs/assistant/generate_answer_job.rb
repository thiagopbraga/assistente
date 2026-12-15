module Assistant
  # Gera a resposta de uma pergunta fora da requisição web (Message#answer_now), mostrando
  # o texto à medida que o modelo escreve. Roda na fila própria "assistant" (Individual Scale).
  class GenerateAnswerJob < ApplicationJob
    queue_as :assistant

    # A conversa pode ter sido apagada enquanto o job esperava: nada a fazer.
    discard_on ActiveRecord::RecordNotFound

    # Sem retry_on de propósito: Answer.for já transforma as falhas esperadas (modelo ou busca
    # fora do ar) num texto amigável, e o answer_now só trabalha numa mensagem pendente.
    def perform(message_id, question)
      Message.find(message_id).answer_now(question)
    end
  end
end
