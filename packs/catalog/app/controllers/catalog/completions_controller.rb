module Catalog
  class CompletionsController < ApplicationController
    def create
      lesson = Course.find(params[:course_id]).lessons.find(params[:lesson_id])

      if Catalog.complete_lesson(lesson_id: lesson.id, student_id: current_student_id)
        flash[:notice] = "Aula marcada como concluída."
      else
        flash[:notice] = "Você já tinha concluído esta aula."
      end

      redirect_to course_lesson_path(lesson.course_id, lesson), status: :see_other
    end
  end
end
