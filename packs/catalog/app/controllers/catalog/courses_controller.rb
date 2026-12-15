module Catalog
  class CoursesController < ApplicationController
    def index
      @courses = Course.order(:title).includes(:lessons)
    end

    def show
      @course = Course.find(params[:id])
      @completed_lesson_ids = LessonCompletion
        .where(student_id: current_student_id, lesson_id: @course.lessons.select(:id))
        .pluck(:lesson_id)
    end
  end
end
