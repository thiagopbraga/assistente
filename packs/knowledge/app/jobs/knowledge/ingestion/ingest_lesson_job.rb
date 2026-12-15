module Knowledge
  module Ingestion
    # Roda na fila própria `knowledge_ingestion`, separada da fila `default`:
    # se a ingestão ficar lenta ou quebrar, o resto do sistema nem percebe.
    class IngestLessonJob < Knowledge::ApplicationJob
      queue_as :knowledge_ingestion

      # Se falhar (banco ocupado, fonte fora do ar...), tenta de novo esperando cada vez mais.
      retry_on StandardError, wait: :polynomially_longer, attempts: 5

      def perform(lesson_id)
        result = IngestLesson.new(lesson_id: lesson_id).call
        Rails.logger.info("module=knowledge job=ingest_lesson lesson_id=#{lesson_id} status=#{result.status} chunks=#{result.chunks}")
      end
    end
  end
end
