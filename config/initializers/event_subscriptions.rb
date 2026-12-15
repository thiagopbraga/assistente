# Aqui o app liga os módulos uns aos outros: evento -> job do módulo que reage.
# Nenhum módulo conhece o outro; só o app conhece todos.
Rails.application.config.after_initialize do
  # O texto de uma aula mudou: o knowledge refaz a cópia e os chunks, na fila dele.
  # O assinante só enfileira e volta (rápido); quem trabalha é o job.
  Shared::EventBus.subscribe("catalog.lesson.content_changed") do |payload|
    Knowledge::Ingestion::IngestLessonJob.perform_later(payload[:lesson_id])
  end
end
