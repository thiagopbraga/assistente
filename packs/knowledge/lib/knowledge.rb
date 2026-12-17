require "knowledge/engine"

# API pública do módulo Knowledge (base de conhecimento: chunks, embeddings e busca).
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Knowledge
  # Tamanho dos vetores. O nomic-embed-text gera 768 números.
  # A coluna vector(768) de knowledge_chunks precisa ter exatamente este tamanho.
  EMBEDDING_DIMENSIONS = 768

  # Configuração própria do módulo (variáveis de ambiente KNOWLEDGE_*).
  mattr_accessor :embedding_provider, default: ENV.fetch("KNOWLEDGE_EMBEDDING_PROVIDER", "ollama").to_sym
  mattr_accessor :embedding_model, default: ENV.fetch("KNOWLEDGE_EMBEDDING_MODEL", "nomic-embed-text")

  # O nomic-embed-text pede um prefixo diferente para documentos e para perguntas.
  # Se trocar para um modelo que não usa prefixo, defina as duas variáveis como vazias.
  mattr_accessor :document_prefix, default: ENV.fetch("KNOWLEDGE_DOCUMENT_PREFIX", "search_document: ")
  mattr_accessor :query_prefix, default: ENV.fetch("KNOWLEDGE_QUERY_PREFIX", "search_query: ")

  # Como o texto das aulas é dividido em chunks (ver Knowledge::Chunking).
  # O limite é em tokens estimados. O nomic-embed-text aceita até 2000, mas trechos
  # menores dão buscas mais precisas (recomendado: no máximo uns 400; as aulas de
  # exemplo são curtas, então usamos 100).
  mattr_accessor :chunk_strategy, default: ENV.fetch("KNOWLEDGE_CHUNK_STRATEGY", "window").to_sym
  mattr_accessor :chunk_max_tokens, default: ENV.fetch("KNOWLEDGE_CHUNK_MAX_TOKENS", "100").to_i
  mattr_accessor :chunk_overlap, default: ENV.fetch("KNOWLEDGE_CHUNK_OVERLAP", "1").to_i

  # Busca (ver Knowledge::Search). max_distance é a distância de cosseno máxima
  # aceita (0 = idêntico, 2 = oposto): resultados mais distantes que isso são descartados.
  # Perguntas boas ficam em torno de 0.22 a 0.34; fora do assunto, 0.34 a 0.38. O corte e o prompt
  # (que manda dizer "não encontrei") trabalham juntos; calibre medindo, na Etapa 7.
  mattr_accessor :max_distance, default: ENV.fetch("KNOWLEDGE_MAX_DISTANCE", "0.36").to_f
  # Qual busca usar: :vector (só significado) ou :hybrid (significado + palavras).
  SEARCH_STRATEGIES = %i[vector hybrid].freeze
  mattr_accessor :search_strategy, default: ENV.fetch("KNOWLEDGE_SEARCH_STRATEGY", "vector").to_sym
  mattr_accessor :search_limit, default: ENV.fetch("KNOWLEDGE_SEARCH_LIMIT", "4").to_i

  # Um trecho de aula encontrado pela busca (o que a API pública devolve).
  # `score` vai de 0 a 1: quanto maior, mais parecido com a pergunta.
  Passage = Data.define(:chunk_id, :lesson_id, :lesson_title, :start_seconds, :content, :score)

  # O texto de uma aula, como o knowledge precisa dele.
  LessonContent = Data.define(:lesson_id, :course_id, :title, :text)

  # Porta de entrada: "dada a aula, me entregue o texto dela". O app liga isso à fonte real
  # (config/initializers/module_wiring.rb). Padrão: nenhuma aula existe.
  mattr_accessor :content_source, default: ->(_lesson_id) { nil }

  # Busca trechos de aulas parecidos com a pergunta. Filtra por curso e/ou por aula.
  # Devolve [Passage] (vazio se nada passar do corte de distância).
  # strategy e max_distance vêm da configuração; passe outros valores para comparar buscas
  # (a avaliação offline da Etapa 7 faz isso) sem mexer na configuração global.
  def self.search(query:, course_id: nil, lesson_id: nil, limit: search_limit, strategy: search_strategy, max_distance: self.max_distance)
    Search.new(strategy:, max_distance:).call(query:, course_id:, lesson_id:, limit:)
  end

  # Quantos documentos e chunks existem hoje, e quantos chunks têm o vetor em dia
  # (mesma regra do Chunk#embedded?: um vetor de outro modelo não conta).
  def self.stats
    chunks = Chunk.count
    { documents: Document.count, chunks:, embedded: chunks - Chunk.pending_embedding.size }
  end
end
