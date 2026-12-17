module Analytics
  # As métricas do assistente, calculadas só com os eventos guardados pelo analytics
  # (todas as contas são feitas no banco).
  module Metrics
    Report = Data.define(
      :questions, :answers, :by_status, :with_sources, :latency_p50_ms, :latency_p95_ms,
      :helpful, :not_helpful, :completions_with_assistant, :completions_without_assistant
    ) do
      def votes = helpful + not_helpful

      # As taxas vão de 0 a 1; nil quando ainda não há dados.
      def with_sources_rate = rate(with_sources, answers)
      def not_found_rate = rate(by_status.fetch("not_found", 0), answers)
      def failure_rate = rate(by_status.fetch("failed", 0), answers)
      def helpful_rate = rate(helpful, votes)

      private
        def rate(part, total)
          total.zero? ? nil : part.fdiv(total)
        end
    end

    def self.report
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
        helpful:, not_helpful:,
        completions_with_assistant: with_assistant, completions_without_assistant: without_assistant
      )
    end

    # Mediana (p50) e p95 do tempo até a resposta pronta, só das respostas respondidas.
    # percentile_cont é uma função do próprio Postgres.
    def self.latency_percentiles(answers)
      values = answers.where("data->>'status' = 'answered'").pick(
        Arel.sql("percentile_cont(ARRAY[0.5, 0.95]) WITHIN GROUP (ORDER BY (data->>'latency_ms')::int)")
      )
      values ? values.map(&:round) : [ nil, nil ]
    end

    # O aluno pode mudar o voto: vale o último de cada mensagem (DISTINCT ON pega a linha
    # mais recente de cada message_id).
    def self.feedback_counts
      last_votes = Event.named("assistant.feedback_given")
                        .select("DISTINCT ON (message_id) message_id, (data->>'helpful')::boolean AS helpful")
                        .order(:message_id, occurred_at: :desc, id: :desc)
      counts = Event.from(last_votes, :last_votes).group("last_votes.helpful").count
      [ counts.fetch(true, 0), counts.fetch(false, 0) ]
    end

    # Conclusões de aula (aluno + aula, sem repetir) de quem perguntou algo ao assistente naquela
    # aula, contra as de quem não perguntou.
    def self.completion_counts
      asked = Event.from("analytics_events questions").where(questions: { name: "assistant.question_asked" })
                   .where("questions.lesson_id = analytics_events.lesson_id AND questions.student_id = analytics_events.student_id")
      completions = Event.named("catalog.lesson.completed").distinct.select(:lesson_id, :student_id, asked.arel.exists.as("asked"))
      counts = Event.from(completions, :analytics_events).group(:asked).count
      [ counts.fetch(true, 0), counts.fetch(false, 0) ]
    end

    private_class_method :latency_percentiles, :feedback_counts, :completion_counts
  end
end
