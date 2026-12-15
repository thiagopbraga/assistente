require "digest"

module Knowledge
  # Um trecho do documento, pequeno o bastante para uma busca precisa.
  class Chunk < ApplicationRecord
    belongs_to :document

    # Gem neighbor: adiciona Chunk.nearest_neighbors(:embedding, vetor, distance: "cosine").
    has_neighbors :embedding

    validates :content, presence: true
    validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                         uniqueness: { scope: :document_id }
    validates :token_count, numericality: { only_integer: true, greater_than: 0 }
    validates :start_seconds, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true

    # Impressão digital do que vira vetor: modelo, prefixo e texto. Se qualquer um mudar,
    # o vetor guardado deixa de valer.
    def self.fingerprint_for(content)
      Digest::SHA256.hexdigest([ Knowledge.embedding_model, Knowledge.document_prefix, content ].join("\u0000"))
    end

    # O chunk já tem um vetor que corresponde ao texto e ao modelo de hoje?
    def embedded?
      embedding.present? && embedding_fingerprint == self.class.fingerprint_for(content)
    end

    # Gera e grava o vetor deste chunk, chamando o modelo pela porta Knowledge::Embedder.
    # Idempotente: se o vetor já está em dia, não gasta outra chamada (e devolve false).
    def embed_now
      return false if embedded?

      update!(embedding: Embedder.embed(content, kind: :document), embedding_fingerprint: self.class.fingerprint_for(content))
      true
    end

    # Enfileira o embedding na fila knowledge_ingestion.
    def embed_later
      Ingestion::EmbedChunkJob.perform_later(id)
    end
  end
end
