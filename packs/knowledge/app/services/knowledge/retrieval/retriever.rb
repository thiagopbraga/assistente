module Knowledge
  module Retrieval
    # Busca por significado: embute a pergunta e acha os chunks com vetores mais próximos.
    class Retriever
      def initialize(max_distance: Knowledge.max_distance)
        @max_distance = max_distance
      end

      # Devolve [Passage], do mais ao menos parecido, já sem os que passam do corte de distância.
      def call(query:, course_id: nil, lesson_id: nil, limit: Knowledge.search_limit)
        return [] if query.to_s.strip.empty?

        vector = Embedder.embed(query.to_s.strip, kind: :query)

        scope = Chunk.where.not(embedding: nil).includes(:document)
        scope = scope.where(document_id: Document.where(course_id: course_id).select(:id)) if course_id
        scope = scope.where(document_id: Document.where(lesson_id: lesson_id).select(:id)) if lesson_id

        scope.nearest_neighbors(:embedding, vector, distance: "cosine")
             .first(limit)
             .select { |chunk| chunk.neighbor_distance <= @max_distance }
             .map { |chunk| passage_for(chunk) }
      end

      private

      def passage_for(chunk)
        Passage.new(
          chunk_id: chunk.id,
          lesson_id: chunk.document.lesson_id,
          lesson_title: chunk.document.title,
          start_seconds: chunk.start_seconds,
          content: chunk.content,
          score: (1 - chunk.neighbor_distance).round(4) # 1 = idêntico; quanto maior, mais parecido
        )
      end
    end
  end
end
