module Knowledge
  # Um trecho do documento, pequeno o bastante para uma busca precisa.
  class Chunk < ApplicationRecord
    belongs_to :document

    validates :content, presence: true
    validates :position, numericality: { only_integer: true, greater_than_or_equal_to: 0 },
                         uniqueness: { scope: :document_id }
    validates :token_count, numericality: { only_integer: true, greater_than: 0 }
    validates :start_seconds, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  end
end
