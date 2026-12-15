module Catalog
  # Registro de que um aluno concluiu uma aula.
  class LessonCompletion < ApplicationRecord
    belongs_to :lesson

    before_validation { self.completed_at ||= Time.current }

    validates :student_id, presence: true
    validates :lesson_id, uniqueness: { scope: :student_id }
  end
end
