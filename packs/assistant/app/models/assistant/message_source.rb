module Assistant
  # Uma fonte citada numa resposta: aula, tempo e o trecho usado.
  class MessageSource < ApplicationRecord
    belongs_to :message

    validates :lesson_id, :lesson_title, :content, presence: true

    # "Rotas e controllers · 01:22" (sem o tempo, quando a fonte não tem).
    def label
      return lesson_title unless start_seconds

      "#{lesson_title} · #{format('%02d:%02d', *start_seconds.divmod(60))}"
    end
  end
end
