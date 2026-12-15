module Knowledge
  module Retrieval
    # Busca híbrida: junta a busca por significado (vetores) com a busca por palavras
    # (full-text do Postgres) e combina as duas listas pela regra RRF
    # (Reciprocal Rank Fusion): cada lista dá a um trecho 1 / (60 + posição), e as notas se somam.
    # Quem aparece bem nas duas listas sobe.
    #
    # Responde à mesma pergunta que o Retriever, com o mesmo contrato (Replaceability).
    class HybridRetriever
      RRF_K = 60

      def initialize(max_distance: Knowledge.max_distance)
        @max_distance = max_distance
      end

      def call(query:, course_id: nil, lesson_id: nil, limit: Knowledge.search_limit)
        return [] if query.to_s.strip.empty?

        scope = Chunk.where.not(embedding: nil).includes(:document)
        scope = scope.where(document_id: Document.where(course_id: course_id).select(:id)) if course_id
        scope = scope.where(document_id: Document.where(lesson_id: lesson_id).select(:id)) if lesson_id

        by_vector = vector_hits(scope, query.to_s.strip, limit * 3)
        by_words = word_hits(scope, query.to_s, limit * 3)

        fuse(by_vector, by_words).first(limit)
      end

      private

      # Os mais parecidos por significado, já sem os que passam do corte de distância.
      def vector_hits(scope, query, how_many)
        vector = Embedder.embed(query, kind: :query)
        scope.nearest_neighbors(:embedding, vector, distance: "cosine")
             .first(how_many)
             .select { |chunk| chunk.neighbor_distance <= @max_distance }
      end

      # Os que têm alguma das palavras da pergunta (ts_rank ordena pelos que casam melhor).
      def word_hits(scope, query, how_many)
        terms = query.scan(/\p{L}{3,}/)
        return [] if terms.empty?

        tsquery = ActiveRecord::Base.sanitize_sql_array([ "to_tsquery('portuguese', ?)", terms.join(" | ") ])
        scope.where("knowledge_chunks.content_tsv @@ #{tsquery}")
             .order(Arel.sql("ts_rank(knowledge_chunks.content_tsv, #{tsquery}) DESC"))
             .limit(how_many)
             .to_a
      end

      def fuse(by_vector, by_words)
        scores = Hash.new(0.0)
        chunks = {}

        [ by_vector, by_words ].each do |list|
          list.each_with_index do |chunk, index|
            scores[chunk.id] += 1.0 / (RRF_K + index + 1)
            chunks[chunk.id] ||= chunk
          end
        end

        best_possible = 2.0 / (RRF_K + 1) # primeiro lugar nas duas listas
        scores.sort_by { |_id, score| -score }.map do |id, score|
          passage_for(chunks[id], (score / best_possible).round(4))
        end
      end

      def passage_for(chunk, score)
        Passage.new(
          chunk_id: chunk.id, lesson_id: chunk.document.lesson_id, lesson_title: chunk.document.title,
          start_seconds: chunk.start_seconds, content: chunk.content, score: score
        )
      end
    end
  end
end
