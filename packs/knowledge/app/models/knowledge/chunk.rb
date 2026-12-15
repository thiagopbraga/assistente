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

    # Chunks sem um vetor em dia (sem vetor, ou com vetor de outro texto ou modelo).
    # A impressão digital é calculada em Ruby, então o filtro é em memória, mas o vetor
    # (768 números por chunk) fica no banco: só id, texto e impressão digital são lidos.
    def self.pending_embedding
      select(:id, :document_id, :content, :embedding_fingerprint).find_each.reject(&:embedded?)
    end

    # O chunk já tem um vetor que corresponde ao texto e ao modelo de hoje?
    # A impressão digital só existe junto com o vetor (check constraint
    # knowledge_chunks_embedding_with_fingerprint), então não é preciso ler o vetor.
    def embedded?
      embedding_fingerprint == self.class.fingerprint_for(content)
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
