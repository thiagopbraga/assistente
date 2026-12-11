require "assistant/engine"

# API pública do módulo Assistant (conversas e respostas).
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Assistant
  # Configuração própria do módulo (variáveis de ambiente ASSISTANT_*).
  mattr_accessor :chat_provider, default: ENV.fetch("ASSISTANT_CHAT_PROVIDER", "ollama").to_sym
  mattr_accessor :chat_model, default: ENV.fetch("ASSISTANT_CHAT_MODEL", "qwen2.5:3b")
end
