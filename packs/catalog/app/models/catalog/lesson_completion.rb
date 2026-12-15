module Catalog
  # Registro de que um aluno concluiu uma aula. A existência do registro é o
  # estado, e o created_at diz quando.
  class LessonCompletion < ApplicationRecord
    belongs_to :lesson

    validates :student_id, presence: true
    validates :lesson_id, uniqueness: { scope: :student_id }
  end
end
