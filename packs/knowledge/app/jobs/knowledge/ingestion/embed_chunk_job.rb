module Knowledge
  module Ingestion
    # Gera o vetor de um chunk. Roda na mesma fila da ingestão (knowledge_ingestion).
    # Um job por chunk (e não um por aula): cada chamada ao modelo é lenta e pode falhar,
    # e assim só o chunk que falhou é refeito.
    class EmbedChunkJob < Knowledge::ApplicationJob
      queue_as :knowledge_ingestion

      # Duas reingestões seguidas (com o Ollama fora do ar) podem enfileirar dois jobs para o
      # mesmo chunk: um de cada vez, e o segundo sai cedo porque o embed_now é idempotente.
      limits_concurrency to: 1, key: ->(chunk_id) { chunk_id }

      # Ollama fora do ar (ou lento): tenta de novo, esperando cada vez mais.
      retry_on StandardError, wait: :polynomially_longer, attempts: 5
      # Declarados depois do retry_on, têm prioridade sobre ele:
      # o chunk pode ter sido apagado por uma nova ingestão da aula (nada a fazer)...
      discard_on ActiveRecord::RecordNotFound
      # ...e um modelo que gera vetores do tamanho errado nunca vai dar certo.
      discard_on Knowledge::Embedder::DimensionMismatch

      def perform(chunk_id)
        chunk = Chunk.find(chunk_id)
        embedded = chunk.embed_now
        Rails.logger.info("module=knowledge job=embed_chunk chunk_id=#{chunk.id} document_id=#{chunk.document_id} embedded=#{embedded}")
      end
    end
  end
end
