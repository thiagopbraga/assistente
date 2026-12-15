module Catalog
  class LessonsController < ApplicationController
    def show
      @course = Course.find(params[:course_id])
      @lesson = @course.lessons.find(params[:id])
      @materials = @lesson.materials.order(:id)
      @previous_lesson = @course.lessons.where(position: ...@lesson.position).reorder(position: :desc).first
      @next_lesson = @course.lessons.where(position: (@lesson.position + 1)..).first
      @completed = Catalog.completed?(lesson_id: @lesson.id, student_id: current_student_id)

      summary = Catalog.find_lesson(@lesson.id)
      @actions = Catalog.lesson_actions.map { |action| action.call(summary) }
    end
  end
end
