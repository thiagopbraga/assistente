# Aqui o app liga os módulos uns aos outros: evento -> job do módulo que reage.
# Nenhum módulo conhece o outro; só o app conhece todos.
#
# Exemplo (Etapa 3):
#
#   Shared::EventBus.subscribe("catalog.lesson.content_changed") do |payload|
#     Knowledge::Ingestion::IngestLessonJob.perform_later(payload[:lesson_id])
#   end
Rails.application.config.after_initialize do
end
