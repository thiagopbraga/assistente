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

  # O knowledge descobre o texto das aulas pela porta Knowledge.content_source.
  Knowledge.content_source = lambda do |lesson_id|
    content = Catalog.lesson_content(lesson_id)
    next unless content

    Knowledge::LessonContent.new(
      lesson_id: content.lesson_id, course_id: content.course_id, title: content.title, text: content.text
    )
  end

  # O catálogo ganha o botão "Perguntar ao assistente" pelo ponto de extensão lesson_actions.
  Catalog.lesson_actions.clear
  Catalog.lesson_actions << lambda do |lesson|
    { label: "Perguntar ao assistente", url: Assistant::Engine.routes.url_helpers.lesson_conversation_path(lesson.id) }
  end
end
