module Analytics
  # As métricas do assistente, calculadas só com os eventos guardados pelo analytics.
  class Metrics
    Report = Data.define(
      :questions, :answers, :by_status, :with_sources, :latency_p50_ms, :latency_p95_ms,
      :helpful, :not_helpful, :completions_with_assistant, :completions_without_assistant
    ) do
      # Fração (0 a 1) de `part` em `total`; nil quando ainda não há dados.
      def rate(part, total = answers)
        total.zero? ? nil : part.fdiv(total)
      end
    end

    def call
      answers = Event.named("assistant.answer_generated")
      p50, p95 = latency_percentiles(answers)
      helpful, not_helpful = feedback_counts
      with_assistant, without_assistant = completion_counts

      Report.new(
        questions: Event.named("assistant.question_asked").count,
        answers: answers.count,
        by_status: answers.group(Arel.sql("data->>'status'")).count,
        with_sources: answers.where("(data->>'has_sources')::boolean").count,
        latency_p50_ms: p50, latency_p95_ms: p95,
        helpful: helpful, not_helpful: not_helpful,
        completions_with_assistant: with_assistant, completions_without_assistant: without_assistant
      )
    end

    private

    # Mediana (p50) e p95 do tempo até a resposta pronta, só das respostas respondidas.
    # percentile_cont é uma função do próprio Postgres.
    def latency_percentiles(answers)
      values = answers.where("data->>'status' = 'answered'").pick(
        Arel.sql("percentile_cont(ARRAY[0.5, 0.95]) WITHIN GROUP (ORDER BY (data->>'latency_ms')::int)")
      )
      values ? values.map(&:round) : [ nil, nil ]
    end

    # O aluno pode mudar o voto: vale o último de cada mensagem.
    def feedback_counts
      last_votes = Event.named("assistant.feedback_given").order(:occurred_at).pluck(:message_id, Arel.sql("data->>'helpful'")).to_h
      [ last_votes.values.count("true"), last_votes.values.count("false") ]
    end

    # Conclusões de aula de quem perguntou algo ao assistente naquela aula, contra as de quem não perguntou.
    def completion_counts
      asked = Event.named("assistant.question_asked").distinct.pluck(:lesson_id, :student_id).to_set
      completions = Event.named("catalog.lesson.completed").distinct.pluck(:lesson_id, :student_id)
      with_assistant = completions.count { |pair| asked.include?(pair) }
      [ with_assistant, completions.size - with_assistant ]
    end
  end
end
