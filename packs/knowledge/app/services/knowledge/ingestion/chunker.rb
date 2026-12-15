module Knowledge
  module Ingestion
    # Divide o texto de uma aula em trechos (chunks).
    #
    # O texto tem dois tipos de linha:
    #   "[00:12] fala da transcrição"  -> um segmento com tempo de início (12 s)
    #   parágrafos de material         -> um segmento sem tempo
    #
    # Estratégias (escolhidas por configuração, KNOWLEDGE_CHUNK_STRATEGY):
    #   :window  junta segmentos seguidos até o limite de tokens, repetindo os últimos
    #            `overlap` segmentos no início do chunk seguinte (a sobreposição evita
    #            perder o contexto de uma frase cortada ao meio);
    #   :segment um chunk por segmento, sem juntar nada.
    class Chunker
      STRATEGIES = %i[window segment].freeze
      TIMESTAMPED_LINE = /\A\[(?<minutes>\d{1,2}):(?<seconds>\d{2})\]\s*(?<text>.+)\z/

      Segment = Data.define(:text, :start_seconds)
      Piece = Data.define(:position, :content, :start_seconds, :token_count)

      attr_reader :strategy, :max_tokens, :overlap

      def initialize(strategy: Knowledge.chunk_strategy, max_tokens: Knowledge.chunk_max_tokens, overlap: Knowledge.chunk_overlap)
        @strategy = strategy.to_sym
        raise ArgumentError, "estratégia desconhecida: #{strategy} (use #{STRATEGIES.join(', ')})" unless STRATEGIES.include?(@strategy)

        @max_tokens = Integer(max_tokens)
        @overlap = Integer(overlap)
        raise ArgumentError, "max_tokens precisa ser maior que zero" unless @max_tokens.positive?
        raise ArgumentError, "overlap não pode ser negativo" if @overlap.negative?
      end

      # Devolve [Piece], na ordem do texto.
      def call(text)
        groups = strategy == :segment ? segments(text).map { |segment| [ segment ] } : window_groups(segments(text))

        groups.each_with_index.map do |group, position|
          content = group.map(&:text).join("\n")
          Piece.new(position: position, content: content, start_seconds: group.first.start_seconds, token_count: self.class.estimate_tokens(content))
        end
      end

      # Descrição das configurações: entra no hash do documento, para que mudar
      # a estratégia faça a ingestão refazer os chunks.
      def settings
        "#{strategy}/#{max_tokens}/#{overlap}"
      end

      # Estimativa grosseira: 1 token ≈ 4 caracteres. Basta para controlar o tamanho.
      def self.estimate_tokens(text)
        (text.length / 4.0).ceil
      end

      private
        def segments(text)
          result = []
          paragraph = []

          flush = lambda do
            result << Segment.new(text: paragraph.join("\n"), start_seconds: nil) if paragraph.any?
            paragraph = []
          end

          text.to_s.each_line do |raw|
            line = raw.strip
            match = TIMESTAMPED_LINE.match(line)

            if match
              flush.call
              seconds = match[:minutes].to_i * 60 + match[:seconds].to_i
              result << Segment.new(text: match[:text], start_seconds: seconds)
            elsif line.empty?
              flush.call
            else
              paragraph << line
            end
          end
          flush.call

          result
        end

        def window_groups(all_segments)
          groups = []
          current = []
          fresh = 0 # quantos segmentos de `current` ainda não foram entregues em nenhum chunk

          all_segments.each do |segment|
            if current.any? && tokens_of(current + [ segment ]) > max_tokens
              groups << current
              current = overlap.zero? ? [] : current.last(overlap)
              current = [] if tokens_of(current + [ segment ]) > max_tokens
              fresh = 0
            end

            current << segment
            fresh += 1
          end

          groups << current if fresh.positive?
          groups
        end

        def tokens_of(group)
          self.class.estimate_tokens(group.map(&:text).join("\n"))
        end
    end
  end
end
