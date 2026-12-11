require "knowledge/engine"

# API pública do módulo Knowledge (base de conhecimento: chunks, embeddings e busca).
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Knowledge
  # Tamanho dos vetores. O nomic-embed-text gera 768 números.
  # A coluna vector(768) da Etapa 4 precisa ter exatamente este tamanho.
  EMBEDDING_DIMENSIONS = 768

  # Configuração própria do módulo (variáveis de ambiente KNOWLEDGE_*).
  mattr_accessor :embedding_provider, default: ENV.fetch("KNOWLEDGE_EMBEDDING_PROVIDER", "ollama").to_sym
  mattr_accessor :embedding_model, default: ENV.fetch("KNOWLEDGE_EMBEDDING_MODEL", "nomic-embed-text")

  # O nomic-embed-text pede um prefixo diferente para documentos e para perguntas.
  # Se trocar para um modelo que não usa prefixo, defina as duas variáveis como vazias.
  mattr_accessor :document_prefix, default: ENV.fetch("KNOWLEDGE_DOCUMENT_PREFIX", "search_document: ")
  mattr_accessor :query_prefix, default: ENV.fetch("KNOWLEDGE_QUERY_PREFIX", "search_query: ")
end
