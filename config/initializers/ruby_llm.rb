# Configuração do provedor de IA (infraestrutura do app).
# O Ollama expõe uma API compatível com a da OpenAI em /v1.
# Os módulos NÃO chamam o RubyLLM direto: usam as "portas"
# Knowledge::Embedder e Assistant::LlmGateway (Passo 8).
RubyLLM.configure do |config|
  config.ollama_api_base = ENV.fetch("OLLAMA_API_BASE", "http://localhost:11434/v1")
  config.logger = Rails.logger
end
