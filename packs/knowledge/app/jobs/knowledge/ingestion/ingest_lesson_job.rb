module Knowledge
  module Ingestion
    # Roda na fila própria `knowledge_ingestion`, separada da fila `default`:
    # se a ingestão ficar lenta ou quebrar, o resto do sistema nem percebe.
    class IngestLessonJob < Knowledge::ApplicationJob
      queue_as :knowledge_ingestion

      # Um job por aula de cada vez: o seed (aula + materiais) dispara vários eventos
      # para a mesma aula, e com mais de uma thread eles disputariam o mesmo documento.
      limits_concurrency to: 1, key: ->(lesson_id) { lesson_id }

      # Se falhar (banco ocupado, fonte fora do ar...), tenta de novo esperando cada vez mais.
      retry_on StandardError, wait: :polynomially_longer, attempts: 5
      # Configuração inválida (ex.: KNOWLEDGE_CHUNK_STRATEGY desconhecida) nunca vai dar certo:
      # descarta sem retry. Declarado depois do retry_on, tem prioridade sobre ele.
      discard_on ArgumentError

      def perform(lesson_id)
        result = IngestLesson.new(lesson_id: lesson_id).call
        Rails.logger.info("module=knowledge job=ingest_lesson lesson_id=#{lesson_id} status=#{result.status} chunks=#{result.chunks}")
      end
    end
  end
end
