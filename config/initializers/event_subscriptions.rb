# Aqui o app liga os módulos uns aos outros: evento -> job do módulo que reage.
# Nenhum módulo conhece o outro; só o app conhece todos.
Rails.application.config.after_initialize do
  # O texto de uma aula mudou: o knowledge refaz a cópia e os chunks, na fila dele.
  # O assinante só enfileira e volta (rápido); quem trabalha é o job.
  #
  # A ingestão NÃO é garantida: o evento sai de um after_commit e a fila mora em outro
  # banco (*_queue), então se o processo cair entre o commit e o perform_later, o job se
  # perde. Quem segura isso é a idempotência (content_hash) e a reconciliação com
  # `bin/rails knowledge:ingest:all`, que pode rodar a qualquer momento.
  Shared::EventBus.subscribe("catalog.lesson.content_changed") do |payload|
    Knowledge::Document.ingest_later(payload[:lesson_id])
  end

  # O analytics guarda uma cópia dos eventos que interessam às métricas, na fila dele.
  # occurred_at vai junto: o job pode rodar bem depois do evento.
  Analytics::Event::TRACKED.each do |name|
    Shared::EventBus.subscribe(name) do |payload|
      Analytics::RecordEventJob.perform_later(name, payload, Time.current)
    end
  end
end
