module Assistant
  # Resposta de mentirinha da Etapa 2: repete a pergunta.
  # Na Etapa 5 ela é trocada por uma resposta de verdade (busca + LLM).
  module EchoAnswerer
    def self.call(question)
      "Recebi sua pergunta: “#{question}”. Ainda não sei responder, a IA entra nas próximas etapas."
    end
  end
end
