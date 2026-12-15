module Catalog
  class Course < ApplicationRecord
    has_many :lessons, -> { ordered }, dependent: :destroy

    validates :title, presence: true, uniqueness: true

    def completed_lesson_ids_for(student_id)
      LessonCompletion.where(student_id:, lesson_id: lessons.select(:id)).pluck(:lesson_id)
    end
  end
end
