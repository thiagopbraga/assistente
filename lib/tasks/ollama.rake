require "net/http"

namespace :ollama do
  desc "Confere se o Ollama está no ar e se os modelos de chat e de embeddings respondem"
  task check: :environment do
    failures = 0

    check = lambda do |label, hint, &block|
      print "#{label}... "
      detail = block.call
      puts "ok (#{detail})"
    rescue => error
      failures += 1
      puts "FALHOU: #{error.class}: #{error.message.to_s.lines.first&.strip}"
      puts "  dica: #{hint}"
    end

    server = URI(RubyLLM.config.ollama_api_base)
    server.path = "/api/version"

    check.call("Servidor Ollama em #{server.host}:#{server.port}", "rode 'systemctl status ollama' ou 'ollama serve'") do
      "versão #{JSON.parse(Net::HTTP.get(server))['version']}"
    end

    check.call("Embeddings (#{Knowledge.embedding_model})", "rode 'ollama pull #{Knowledge.embedding_model}'") do
      vector = Knowledge::Embedder.embed("Rails é um framework web em Ruby")
      "#{vector.length} números"
    end

    check.call("Chat (#{Assistant.chat_model})", "rode 'ollama pull #{Assistant.chat_model}'") do
      answer = Assistant::LlmGateway.ask(
        "Responda apenas com a palavra: ok",
        instructions: "Responda em português do Brasil."
      )
      "respondeu: #{answer.strip[0, 40].inspect}"
    end

    abort "\n#{failures} verificação(ões) falharam." if failures.positive?
    puts "\nTudo certo: o Ollama está pronto."
  end
end
