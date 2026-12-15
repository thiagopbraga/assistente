require "digest"

module Knowledge
  module Ingestion
    # Caso de uso: atualiza a cópia de uma aula e refaz os chunks dela.
    # É idempotente: se o conteúdo e as configurações não mudaram, não faz nada.
    class IngestLesson
      Result = Data.define(:status, :chunks) # status: :created, :updated, :unchanged ou :removed

      def initialize(lesson_id:, source: Knowledge.content_source, chunker: Chunker.new)
        @lesson_id = lesson_id
        @source = source
        @chunker = chunker
      end

      def call
        content = @source.call(@lesson_id)
        # Aula apagada ou sem texto nenhum: não há o que buscar.
        return remove_document if content.nil? || content.text.blank?

        digest = Digest::SHA256.hexdigest([ content.title, content.text, @chunker.settings ].join("\u0000"))
        document = Document.find_or_initialize_by(lesson_id: @lesson_id)

        if document.current?(digest)
          Result.new(status: :unchanged, chunks: document.chunks.size)
        else
          replace_chunks(document, content, digest)
        end
      end

      private
        def replace_chunks(document, content, digest)
          status = document.persisted? ? :updated : :created
          pieces = @chunker.call(content.text)

          Document.transaction do
            document.update!(course_id: content.course_id, title: content.title, content: content.text, content_hash: digest)
            document.chunks.destroy_all
            pieces.each do |piece|
              document.chunks.create!(
                position: piece.position, content: piece.content,
                start_seconds: piece.start_seconds, token_count: piece.token_count
              )
            end
          end

          Result.new(status: status, chunks: pieces.size)
        end

        # A aula foi apagada (ou ficou sem conteúdo): tira a cópia da busca.
        def remove_document
          Document.where(lesson_id: @lesson_id).destroy_all
          Result.new(status: :removed, chunks: 0)
        end
    end
  end
end
