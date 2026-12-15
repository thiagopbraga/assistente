module Assistant
  # Porta do módulo para o modelo de chat.
  # Nenhuma outra classe chama RubyLLM.chat direto: se o provedor mudar,
  # só este arquivo muda.
  module LlmGateway
    # Faz uma pergunta e devolve o texto da resposta.
    # Se receber um bloco, ele é chamado a cada pedaço de texto (streaming).
    def self.ask(prompt, instructions: nil, &on_chunk)
      chat = RubyLLM.chat(
        model: Assistant.chat_model,
        provider: Assistant.chat_provider,
        assume_model_exists: true # modelos do Ollama não estão no catálogo da gem
      )
      chat.with_instructions(instructions) if instructions

      response =
        if on_chunk
          chat.ask(prompt) { |chunk| on_chunk.call(chunk.content.to_s) }
        else
          chat.ask(prompt)
        end

      response.content
    end
  end
end
