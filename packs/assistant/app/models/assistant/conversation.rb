module Assistant
  class Conversation < ApplicationRecord
    has_many :messages, -> { order(:id) }, dependent: :destroy

    validates :lesson_id, :student_id, presence: true
    validates :lesson_id, uniqueness: { scope: :student_id }

    # O canal (Turbo Streams) por onde as respostas chegam à página. Não usa o id de propósito:
    # a página assina o canal antes de a conversa existir no banco (ela nasce na primeira pergunta).
    def stream_name
      [ model_name.param_key, student_id, lesson_id ].join(":")
    end

    # Uma conversa por aluno e por aula.
    def self.for(student_id:, lesson_id:)
      find_or_create_by!(student_id: student_id, lesson_id: lesson_id)
    rescue ActiveRecord::RecordNotUnique
      find_by!(student_id: student_id, lesson_id: lesson_id)
    end
  end
end
