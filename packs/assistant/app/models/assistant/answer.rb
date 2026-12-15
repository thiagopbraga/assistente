module Assistant
  # A resposta do assistente a uma pergunta: o texto, os trechos citados e como terminou.
  #
  # Answer.for busca trechos das aulas pela porta Assistant.retrieval, monta o prompt com os
  # trechos numerados, chama o modelo pela porta LlmGateway e escolhe as fontes citadas.
  class Answer
    NOT_FOUND_TEXT = "Não encontrei isso nas aulas.".freeze
    FAILED_TEXT = "Não consegui responder agora. Tente de novo em instantes.".freeze

    INSTRUCTIONS = <<~TEXT.freeze
      Você é o assistente de um curso online. Responda em português, com suas palavras, em no máximo 3 frases.
      Use SOMENTE os trechos numerados das aulas que vêm abaixo. Não invente nada.
      Depois de cada afirmação, cite o trecho em que ela está apoiada, com o número entre colchetes, como [1].
      Se os trechos não responderem à pergunta, responda exatamente: #{NOT_FOUND_TEXT}
    TEXT

    # status: :answered, :not_found ou :failed. sources: [Assistant::Passage] citados.
    attr_reader :text, :sources, :status

    def initialize(text:, status:, sources: [])
      @text = text
      @sources = sources
      @status = status
    end

    class << self
      # Os três caminhos: a busca não achou nada (nem chama o modelo), o modelo respondeu
      # (ou disse que não sabe) e algo falhou no caminho.
      # Se receber um bloco, ele é chamado a cada pedaço de texto que o modelo escreve (streaming).
      def for(question:, lesson:, retrieval: Assistant.retrieval, gateway: LlmGateway, &on_text)
        passages = retrieval.call(query: question, course_id: lesson.course_id, lesson_id: nil, limit: Assistant.passages_limit)

        if passages.empty?
          not_found
        else
          text = gateway.ask(prompt_for(question, passages), instructions: INSTRUCTIONS, &on_text).to_s.strip
          if text.empty? || text.include?(NOT_FOUND_TEXT)
            not_found
          else
            new(text:, sources: cited(text, passages), status: :answered)
          end
        end
      rescue LlmGateway::Unavailable, RetrievalFailed => error
        Rails.logger.warn("module=assistant answer=failed error=#{error.message.to_s.lines.first&.strip}")
        failed
      end

      # A resposta amigável de quando não deu para responder.
      def failed
        new(text: FAILED_TEXT, status: :failed)
      end

      private
        def not_found
          new(text: NOT_FOUND_TEXT, status: :not_found)
        end

        def prompt_for(question, passages)
          numbered = passages.each_with_index.map do |passage, index|
            where = [ passage.lesson_title, (Timestamp.format(passage.start_seconds) if passage.start_seconds) ].compact.join(", ")
            "[#{index + 1}] (#{where}) #{passage.content.squish}"
          end

          "Trechos das aulas:\n#{numbered.join("\n")}\n\nPergunta: #{question}"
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
end
