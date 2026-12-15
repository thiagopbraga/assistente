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
  end
end
