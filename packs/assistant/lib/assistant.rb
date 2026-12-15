require "assistant/engine"

# API pública do módulo Assistant (conversas e respostas).
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Assistant
  # Configuração própria do módulo (variáveis de ambiente ASSISTANT_*).
  mattr_accessor :chat_provider, default: ENV.fetch("ASSISTANT_CHAT_PROVIDER", "ollama").to_sym
  mattr_accessor :chat_model, default: ENV.fetch("ASSISTANT_CHAT_MODEL", "qwen2.5:3b")

  # O que o assistente precisa saber de uma aula (e nada além disso).
  # `url` é a página da aula, para o link "Voltar para a aula".
  LessonInfo = Data.define(:id, :course_id, :title, :url)

  # Porta de entrada: "dada a aula, me diga quem ela é". O app (config/initializers/module_wiring.rb)
  # liga isso à fonte real. O assistente não sabe de onde vêm os dados.
  # Padrão: nenhuma aula existe.
  mattr_accessor :lesson_lookup, default: ->(_lesson_id) { nil }

  # Devolve um LessonInfo, ou nil se a aula não existe.
  def self.lesson_info(lesson_id)
    lesson_lookup.call(lesson_id)
  end

  # A busca não respondeu (por exemplo, o modelo de embeddings está fora do ar).
  # Quem liga a porta `retrieval` traduz os erros da busca para este.
  class RetrievalFailed < StandardError; end

  # Um trecho de aula que a busca encontrou (o que o assistente precisa saber dele).
  Passage = Data.define(:lesson_id, :lesson_title, :start_seconds, :content, :score)

  # Porta da busca: "dada a pergunta, me traga trechos das aulas". O app liga isso à busca real
  # (config/initializers/module_wiring.rb). Recebe query:, course_id:, lesson_id: e limit:
  # e devolve [Assistant::Passage]. Padrão: não acha nada.
  mattr_accessor :retrieval, default: ->(query:, course_id:, lesson_id:, limit:) { [] }

  # Quantos trechos entram no prompt (o modelo roda em CPU: prompt curto = resposta mais rápida).
  mattr_accessor :passages_limit, default: ENV.fetch("ASSISTANT_PASSAGES_LIMIT", "4").to_i

  # Streaming: de quanto em quanto tempo (segundos) a tela recebe o texto parcial. 0 = a cada pedaço.
  mattr_accessor :stream_interval, default: ENV.fetch("ASSISTANT_STREAM_INTERVAL", "0.15").to_f

  # Depois de quantos segundos uma resposta "em andamento" é mostrada como "demorou demais".
  mattr_accessor :answer_timeout, default: ENV.fetch("ASSISTANT_ANSWER_TIMEOUT", "180").to_i
end
