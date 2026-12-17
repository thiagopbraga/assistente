module Assistant
  # O voto do aluno numa resposta do assistente ("útil" ou "não útil").
  class Feedback < ApplicationRecord
    belongs_to :message

    validates :helpful, inclusion: { in: [ true, false ], message: "precisa ser útil ou não útil" }
  end
end
