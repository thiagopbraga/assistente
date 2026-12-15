module Knowledge
  # Porta do módulo para o provedor de embeddings.
  # Nenhuma outra classe chama RubyLLM.embed direto: se o provedor mudar,
  # só este arquivo muda.
  module Embedder
    class DimensionMismatch < StandardError; end

    # O provedor de embeddings não respondeu (fora do ar, demorou demais).
    class Unavailable < StandardError; end

    PREFIXES = { document: :document_prefix, query: :query_prefix }.freeze

    # kind: :document para textos que vão ser buscados (chunks),
    #       :query para a pergunta do aluno.
    def self.embed(text, kind: :document)
      prefix = Knowledge.public_send(PREFIXES.fetch(kind))

      result = RubyLLM.embed(
        "#{prefix}#{text}",
        model: Knowledge.embedding_model,
        provider: Knowledge.embedding_provider,
        assume_model_exists: true # modelos do Ollama não estão no catálogo da gem
      )

      vector = result.vector
      unless vector.length == EMBEDDING_DIMENSIONS
        raise DimensionMismatch,
              "o modelo #{Knowledge.embedding_model} gerou #{vector.length} números, " \
              "mas a coluna espera #{EMBEDDING_DIMENSIONS}"
      end

      vector
    rescue Faraday::Error, RubyLLM::Error => error
      raise Unavailable, "#{error.class}: #{error.message}"
    end
  end
end
