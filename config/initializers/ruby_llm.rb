# Configuração do provedor de IA (infraestrutura do app).
# O Ollama expõe uma API compatível com a da OpenAI em /v1.
# Os módulos NÃO chamam o RubyLLM direto: usam as "portas"
# Knowledge::Embedder e Assistant::LlmGateway (Passo 8).
RubyLLM.configure do |config|
  config.ollama_api_base = ENV.fetch("OLLAMA_API_BASE", "http://localhost:11434/v1")
  config.logger = Rails.logger

  # Modelo local em CPU pode demorar. O padrão da gem é 300 s; 120 s é suficiente para respostas
  # curtas. E no máximo 1 nova tentativa (a gem faz mais por padrão): cada tentativa a mais
  # atrasaria o aviso "Não consegui responder agora".
  config.request_timeout = ENV.fetch("OLLAMA_REQUEST_TIMEOUT", "120").to_i
  config.max_retries = ENV.fetch("OLLAMA_MAX_RETRIES", "1").to_i
end
