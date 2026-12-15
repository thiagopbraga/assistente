module Catalog
  class CoursesController < ApplicationController
    def index
      @courses = Course.order(:title).includes(:lessons)
    end

    def show
      @course = Course.find(params[:id])
      @completed_lesson_ids = @course.completed_lesson_ids_for(current_student_id)
    end
  end
end
