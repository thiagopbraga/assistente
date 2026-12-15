require "catalog/engine"

# API pública do módulo Catalog (cursos, aulas e conclusão de aula).
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Catalog
  # Os dados de uma aula que podem atravessar a fronteira do módulo.
  LessonSummary = Data.define(:id, :course_id, :title, :position)

  # O texto completo de uma aula (transcrição + materiais), para quem precisa indexá-lo.
  LessonContent = Data.define(:lesson_id, :course_id, :title, :text)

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

  # Devolve o texto da aula (transcrição e materiais, nesta ordem), ou nil se a aula não existe.
  def self.lesson_content(lesson_id)
    lesson = Lesson.includes(:materials).find_by(id: lesson_id)
    return unless lesson

    parts = [ lesson.transcript.to_s.strip ]
    lesson.materials.sort_by(&:id).each { |material| parts << "Material: #{material.title}\n#{material.body.strip}" }

    LessonContent.new(
      lesson_id: lesson.id, course_id: lesson.course_id, title: lesson.title,
      text: parts.compact_blank.join("\n\n")
    )
  end

  # Os ids de todas as aulas (para reprocessar tudo, por exemplo).
  def self.lesson_ids
    Lesson.order(:id).ids
  end

  # Marca a aula como concluída para o aluno.
  # Devolve true na primeira vez (e publica o evento) e false se já estava
  # concluída ou se a aula não existe.
  def self.complete_lesson(lesson_id:, student_id:)
    lesson = Lesson.find_by(id: lesson_id)

    if lesson
      lesson.complete(student_id:)
    else
      false
    end
  end

  def self.completed?(lesson_id:, student_id:)
    LessonCompletion.exists?(lesson_id:, student_id:)
  end

  def self.summary_for(lesson)
    LessonSummary.new(id: lesson.id, course_id: lesson.course_id, title: lesson.title, position: lesson.position)
  end
  private_class_method :summary_for
end
