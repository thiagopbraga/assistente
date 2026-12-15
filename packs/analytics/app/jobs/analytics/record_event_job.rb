module Analytics
  # Guarda um evento de outro módulo. Roda na fila "analytics": se o analytics estiver lento
  # ou fora do ar, o chat e o catálogo nem percebem (Fail Independence).
  class RecordEventJob < ApplicationJob
    queue_as :analytics

    # Banco fora do ar: tenta de novo mais tarde. Um evento inválido é bug: falha na hora, sem repetir.
    retry_on ActiveRecord::ConnectionNotEstablished, wait: :polynomially_longer, attempts: 5

    def perform(name, payload, occurred_at)
      Event.create!(
        name: name,
        lesson_id: payload[:lesson_id],
        student_id: payload[:student_id],
        message_id: payload[:message_id],
        data: payload,
        occurred_at: occurred_at
      )
    end
  end
end
