module Analytics
  # Avaliação offline da busca: roda perguntas com a resposta conhecida (o "conjunto de ouro")
  # e mede se a aula certa aparece entre os k primeiros resultados.
  #
  # Não conhece o knowledge: recebe `search`, uma função pergunta -> [títulos das aulas, em ordem].
  # Quem liga isso à busca real é o app (lib/tasks/analytics.rake).
  class RetrievalEval
    # expected = título da aula que responde; nil = pergunta fora do curso (o certo é não achar nada).
    Case = Data.define(:question, :expected)
    Outcome = Data.define(:question, :expected, :found, :rank)

    Result = Data.define(:k, :outcomes) do
      def in_course = outcomes.select(&:expected)
      def off_topic = outcomes.reject(&:expected)

      # Hit rate@k: fração das perguntas do curso em que a aula certa veio entre as k primeiras.
      def hit_rate = ratio(in_course.count(&:rank), in_course.size)

      # MRR (Mean Reciprocal Rank): média de 1/posição da aula certa (1º = 1, 2º = 0,5, não achou = 0).
      def mrr = ratio(in_course.sum { |outcome| outcome.rank ? 1.0 / outcome.rank : 0.0 }, in_course.size)

      # Fora do curso, o certo é não devolver nada. Quantas vezes a busca devolveu algo mesmo assim?
      def false_positive_rate = ratio(off_topic.count { |outcome| outcome.found.any? }, off_topic.size)

      private
        def ratio(part, total) = total.zero? ? nil : (part.to_f / total).round(3)
    end

    def self.load_cases(path)
      YAML.load_file(path).map { |row| Case.new(question: row.fetch("question"), expected: row["expected"]) }
    end

    def initialize(search:, k: 4)
      @search = search
      @k = k
    end

    def score(cases)
      outcomes = cases.map do |test_case|
        found = @search.call(test_case.question).first(@k)
        position = test_case.expected && found.index(test_case.expected)
        Outcome.new(question: test_case.question, expected: test_case.expected, found: found, rank: position && position + 1)
      end
      Result.new(k: @k, outcomes: outcomes)
    end
  end
end
