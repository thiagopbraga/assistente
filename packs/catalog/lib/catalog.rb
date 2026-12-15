require "catalog/engine"

# API pública do módulo Catalog (cursos, aulas e conclusão de aula).
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Catalog
  # Os dados de uma aula que podem atravessar a fronteira do módulo.
  LessonSummary = Data.define(:id, :course_id, :title, :position)

  # Ações extras mostradas na página da aula, registradas por quem monta o app
  # (config/initializers/module_wiring.rb). Assim o catálogo não precisa conhecer
  # nenhum outro módulo. Cada ação é um lambda:
  #   ->(lesson_summary) { { label: "Texto do link", url: "/caminho" } }
  mattr_accessor :lesson_actions, default: []

  # Devolve um LessonSummary, ou nil se a aula não existe.
  def self.find_lesson(lesson_id)
    lesson = Lesson.find_by(id: lesson_id)
    summary_for(lesson) if lesson
  end

  # Devolve a lista de LessonSummary do curso, na ordem das aulas.
  def self.lessons_for_course(course_id)
    Lesson.where(course_id: course_id).ordered.map { |lesson| summary_for(lesson) }
  end

  # Marca a aula como concluída para o aluno.
  # Devolve true na primeira vez (e publica o evento) e false se já estava
  # concluída ou se a aula não existe.
  # Dois cliques ao mesmo tempo podem passar os dois pela validação de
  # unicidade; o índice único barra o segundo com RecordNotUnique.
  def self.complete_lesson(lesson_id:, student_id:)
    if LessonCompletion.new(lesson_id:, student_id:).save
      Shared::EventBus.publish("catalog.lesson.completed", lesson_id:, student_id:)
      true
    else
      false
    end
  rescue ActiveRecord::RecordNotUnique
    false
  end

  def self.completed?(lesson_id:, student_id:)
    LessonCompletion.exists?(lesson_id: lesson_id, student_id: student_id)
  end

  def self.summary_for(lesson)
    LessonSummary.new(id: lesson.id, course_id: lesson.course_id, title: lesson.title, position: lesson.position)
  end
  private_class_method :summary_for
end
