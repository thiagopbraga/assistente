require "digest"

module Knowledge
  # A cópia do texto de uma aula que a busca usa.
  # É dado do knowledge: o catálogo nunca lê esta tabela, e o knowledge nunca lê as do catálogo.
  class Document < ApplicationRecord
    has_many :chunks, -> { order(:position) }, dependent: :destroy

    validates :lesson_id, :course_id, :title, :content, :content_hash, presence: true
    validates :lesson_id, uniqueness: true

    # Resultado de uma ingestão. status: :created, :updated, :unchanged ou :removed
    IngestionResult = Data.define(:status, :chunks)

    # Atualiza a cópia da aula e refaz os chunks dela, pegando o texto pela porta
    # Knowledge.content_source. É idempotente: se o conteúdo e a configuração do
    # chunking não mudaram, não faz nada.
    def self.ingest_now(lesson_id, source: Knowledge.content_source, chunking: Chunking.new)
      content = source.call(lesson_id)

      # Aula apagada ou sem texto nenhum: não há o que buscar.
      if content.nil? || content.text.blank?
        where(lesson_id:).destroy_all
        IngestionResult.new(status: :removed, chunks: 0)
      else
        find_or_initialize_by(lesson_id:).ingest(content, chunking:)
      end
    end

    # Enfileira a ingestão na fila knowledge_ingestion (quem chama não precisa conhecer o job).
    def self.ingest_later(lesson_id)
      Ingestion::IngestLessonJob.perform_later(lesson_id)
    end

    def ingest(content, chunking:)
      digest = Digest::SHA256.hexdigest([ content.title, content.text, chunking.settings ].join("\u0000"))

      result =
        if current?(digest)
          IngestionResult.new(status: :unchanged, chunks: chunks.size)
        else
          status = persisted? ? :updated : :created
          pieces = chunking.split(content.text)
          replace_chunks(content, digest, pieces)
          IngestionResult.new(status:, chunks: pieces.size)
        end

      # Mesmo sem mudanças, pede de novo os embeddings que faltam: se o Ollama estava fora
      # do ar e os jobs esgotaram as tentativas, basta reingerir para consertar.
      embed_missing_chunks_later
      result
    end

    # Enfileira o embedding de cada chunk que ainda não tem um vetor válido.
    # Chamado só depois de gravar (fora da transação), para o job nunca rodar antes do chunk existir.
    def embed_missing_chunks_later
      chunks.select(:id, :document_id, :content, :embedding_fingerprint).reject(&:embedded?).each(&:embed_later)
    end

    # Já foi ingerido com este conteúdo e esta configuração? Então não há o que refazer.
    def current?(digest)
      persisted? && content_hash == digest && chunks.any?
    end

    private
      # Tudo ou nada: o documento nunca fica com metade dos chunks.
      # Chunks novos com o mesmo texto de um antigo herdam o vetor dele (nada de gastar à toa).
      def replace_chunks(content, digest, pieces)
        reusable = reusable_embeddings

        transaction do
          update!(course_id: content.course_id, title: content.title, content: content.text, content_hash: digest)
          chunks.destroy_all
          pieces.each do |piece|
            fingerprint = Chunk.fingerprint_for(piece.content)
            embedding = reusable[fingerprint]

            chunks.create!(
              position: piece.position, content: piece.content,
              start_seconds: piece.start_seconds, token_count: piece.token_count,
              embedding:, embedding_fingerprint: (fingerprint if embedding)
            )
          end
        end
      end

      # { impressão digital => vetor } dos chunks atuais que têm um vetor em dia.
      def reusable_embeddings
        return {} unless persisted?

        chunks.select(&:embedded?).to_h { |chunk| [ chunk.embedding_fingerprint, chunk.embedding ] }
      end
  end
end
