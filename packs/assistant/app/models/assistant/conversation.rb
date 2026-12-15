module Assistant
  class Conversation < ApplicationRecord
    has_many :messages, -> { order(:id) }, dependent: :destroy

    validates :lesson_id, :student_id, presence: true
    validates :lesson_id, uniqueness: { scope: :student_id }

    # Uma conversa por aluno e por aula.
    def self.for(student_id:, lesson_id:)
      find_or_create_by!(student_id: student_id, lesson_id: lesson_id)
    rescue ActiveRecord::RecordNotUnique
      find_by!(student_id: student_id, lesson_id: lesson_id)
    end
  end
end
