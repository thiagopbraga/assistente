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
end
