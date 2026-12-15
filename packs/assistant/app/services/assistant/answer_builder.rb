module Assistant
  # Monta a resposta do assistente: busca trechos das aulas, monta o prompt,
  # chama o modelo e devolve o texto com as fontes.
  class AnswerBuilder
    NOT_FOUND_TEXT = "Não encontrei isso nas aulas.".freeze
    FAILED_TEXT = "Não consegui responder agora. Tente de novo em instantes.".freeze

    INSTRUCTIONS = <<~TEXT.freeze
      Você é o assistente de um curso online. Responda em português, com suas palavras, em no máximo 3 frases.
      Use SOMENTE os trechos numerados das aulas que vêm abaixo. Não invente nada.
      Depois de cada afirmação, cite o trecho em que ela está apoiada, com o número entre colchetes, como [1].
      Se os trechos não responderem à pergunta, responda exatamente: #{NOT_FOUND_TEXT}
    TEXT

    # status: :answered, :not_found ou :failed. sources: [Assistant::Passage] citados.
    Answer = Data.define(:text, :sources, :status)

    def initialize(retrieval: Assistant.retrieval, gateway: LlmGateway)
      @retrieval = retrieval
      @gateway = gateway
    end

    def call(question:, lesson:)
      passages = @retrieval.call(query: question, course_id: lesson.course_id, lesson_id: nil, limit: Assistant.passages_limit)
      # Sem trecho nenhum não vale chamar o modelo: ele só inventaria uma resposta.
      return Answer.new(text: NOT_FOUND_TEXT, sources: [], status: :not_found) if passages.empty?

      text = @gateway.ask(prompt_for(question, passages), instructions: INSTRUCTIONS).to_s.strip
      return Answer.new(text: NOT_FOUND_TEXT, sources: [], status: :not_found) if text.empty? || text.include?(NOT_FOUND_TEXT)

      Answer.new(text: text, sources: cited(text, passages), status: :answered)
    rescue LlmGateway::Unavailable, RetrievalFailed => error
      Rails.logger.warn("module=assistant answer=failed error=#{error.message.to_s.lines.first&.strip}")
      Answer.new(text: FAILED_TEXT, sources: [], status: :failed)
    end

    private

    def prompt_for(question, passages)
      numbered = passages.each_with_index.map do |passage, index|
        "[#{index + 1}] (#{passage.lesson_title}#{time_for(passage)}) #{passage.content.squish}"
      end

      "Trechos das aulas:\n#{numbered.join("\n")}\n\nPergunta: #{question}"
    end

    def time_for(passage)
      return "" unless passage.start_seconds

      ", #{format('%02d:%02d', *passage.start_seconds.divmod(60))}"
    end

    # As fontes são os trechos que o modelo citou ([1], [2]...). Se ele não citou nenhum,
    # mostramos todos os que foram consultados.
    def cited(text, passages)
      numbers = text.scan(/\[(\d+)\]/).flatten.map(&:to_i).uniq
      chosen = numbers.filter_map { |number| passages[number - 1] if number.between?(1, passages.size) }
      chosen.empty? ? passages : chosen
    end
  end
end
