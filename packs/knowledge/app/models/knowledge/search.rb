module Knowledge
  # Busca de trechos das aulas parecidos com uma pergunta (a API pública é Knowledge.search).
  #
  # Duas estratégias, com o mesmo contrato (devolvem [Passage], do mais ao menos parecido):
  # - :vector, por significado: embute a pergunta e acha os chunks de vetor mais próximo,
  #   descartando os que passam de max_distance;
  # - :hybrid, significado + palavras: junta a lista por vetores com a busca full-text do
  #   Postgres pela regra RRF (Reciprocal Rank Fusion: cada lista dá 1 / (60 + posição) a um
  #   trecho, e as notas se somam).
  #
  # Nas duas, o corte de distância decide se há algo a responder: se nada passa do corte,
  # a busca devolve [] e o assistente responde "não encontrei" sem chamar o modelo.
  # As palavras só reordenam e completam a lista quando a pergunta já é do assunto.
  class Search
    RRF_K = 60

    def initialize(strategy: Knowledge.search_strategy, max_distance: Knowledge.max_distance)
      @strategy = strategy.to_sym
      @max_distance = max_distance
    end

    def call(query:, course_id: nil, lesson_id: nil, limit: Knowledge.search_limit)
      text = query.to_s.strip
      return [] if text.empty?

      chunks = Chunk.searchable(course_id:, lesson_id:)
      vector = Embedder.embed(text, kind: :query)

      if hybrid?
        by_vector = chunks.nearest_to(vector, max_distance: @max_distance, limit: limit * 3)
        by_vector.empty? ? [] : fuse(by_vector, chunks.matching_words(text, limit: limit * 3)).first(limit)
      else
        chunks.nearest_to(vector, max_distance: @max_distance, limit:)
              .map { |chunk| chunk.to_passage(score: (1 - chunk.neighbor_distance).round(4)) }
      end
    end

    private
      def hybrid?
        @strategy == :hybrid
      end

      # A nota híbrida é a soma RRF normalizada (1 = primeiro lugar nas duas listas).
      # Não é 1 - distância: não compare com a nota da busca por vetores.
      def fuse(*lists)
        scores = Hash.new(0.0)
        chunks = {}

        lists.each do |list|
          list.each_with_index do |chunk, index|
            scores[chunk.id] += 1.0 / (RRF_K + index + 1)
            chunks[chunk.id] ||= chunk
          end
        end

        best_possible = 2.0 / (RRF_K + 1)
        scores.sort_by { |_id, score| -score }.map do |id, score|
          chunks[id].to_passage(score: (score / best_possible).round(4))
        end
      end
  end
end
