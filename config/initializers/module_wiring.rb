# Aqui o app liga os módulos pelas portas que cada um declarou.
# Só o app conhece todos; os módulos continuam sem conhecer uns aos outros.
Rails.application.config.to_prepare do
  # O assistente descobre dados da aula pela porta Assistant.lesson_lookup.
  Assistant.lesson_lookup = lambda do |lesson_id|
    lesson = Catalog.find_lesson(lesson_id)
    next unless lesson

    Assistant::LessonInfo.new(
      id: lesson.id,
      course_id: lesson.course_id,
      title: lesson.title,
      url: Catalog::Engine.routes.url_helpers.course_lesson_path(lesson.course_id, lesson.id)
    )
  end

  # O catálogo ganha o botão "Perguntar ao assistente" pelo ponto de extensão lesson_actions.
  Catalog.lesson_actions.clear
  Catalog.lesson_actions << lambda do |lesson|
    { label: "Perguntar ao assistente", url: Assistant::Engine.routes.url_helpers.lesson_conversation_path(lesson.id) }
  end
end
