module Assistant
  # Uma fonte citada numa resposta: aula, tempo, link e o trecho usado, copiados na hora da resposta.
  class MessageSource < ApplicationRecord
    belongs_to :message

    validates :lesson_id, :lesson_title, :content, presence: true

    # "Rotas e controllers · 01:22" (sem o tempo, quando a fonte não tem).
    def label
      return lesson_title unless start_seconds

      "#{lesson_title} · #{Timestamp.format(start_seconds)}"
    end
  end
end
