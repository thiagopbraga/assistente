module Assistant
  # Caso de uso: o aluno faz uma pergunta e o assistente responde.
  class AskQuestion
    Result = Data.define(:user_message, :assistant_message) do
      def success? = assistant_message.present?
    end

    # answerer: qualquer objeto com call(question:, lesson:) que devolva um AnswerBuilder::Answer.
    def initialize(conversation:, content:, lesson:, answerer: AnswerBuilder.new)
      @conversation = conversation
      @content = content.to_s
      @lesson = lesson
      @answerer = answerer
    end

    def call
      user_message = @conversation.messages.build(role: :user, content: @content)
      return Result.new(user_message: user_message, assistant_message: nil) unless user_message.save

      Shared::EventBus.publish(
        "assistant.question_asked",
        conversation_id: @conversation.id, lesson_id: @conversation.lesson_id, student_id: @conversation.student_id
      )

      answer = @answerer.call(question: user_message.content, lesson: @lesson)
      assistant_message = save_answer(answer)
      Result.new(user_message: user_message, assistant_message: assistant_message)
    end

    private

    def save_answer(answer)
      Message.transaction do
        message = @conversation.messages.create!(role: :assistant, content: answer.text)
        answer.sources.each_with_index do |source, position|
          message.sources.create!(
            position: position, lesson_id: source.lesson_id, lesson_title: source.lesson_title,
            start_seconds: source.start_seconds, content: source.content
          )
        end
        message
      end
    end
  end
end
