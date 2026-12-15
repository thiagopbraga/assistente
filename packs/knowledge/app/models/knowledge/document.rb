module Knowledge
  # A cópia do texto de uma aula que a busca usa.
  # É dado do knowledge: o catálogo nunca lê esta tabela, e o knowledge nunca lê as do catálogo.
  class Document < ApplicationRecord
    has_many :chunks, -> { order(:position) }, dependent: :destroy

    validates :lesson_id, :course_id, :title, :content, :content_hash, presence: true
    validates :lesson_id, uniqueness: true

    # Já foi ingerido com este conteúdo e esta configuração? Então não há o que refazer.
    def current?(digest)
      persisted? && content_hash == digest && chunks.any?
    end
  end
end
