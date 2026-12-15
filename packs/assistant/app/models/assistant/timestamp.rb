module Assistant
  # "01:22" a partir de 82 segundos. Um formato só para o prompt e para as fontes na tela.
  module Timestamp
    def self.format(seconds)
      Kernel.format("%02d:%02d", *seconds.divmod(60))
    end
  end
end
