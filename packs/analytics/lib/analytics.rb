require "analytics/engine"

# API pública do módulo Analytics.
# Só o que estiver definido aqui pode ser usado por outros módulos.
module Analytics
  # Login da página de métricas (HTTP Basic, até existir um login de admin).
  # Sem ANALYTICS_PASSWORD, a senha é aleatória: a página fica fechada até alguém configurá-la.
  mattr_accessor :metrics_user, default: ENV.fetch("ANALYTICS_USER", "admin")
  mattr_accessor :metrics_password, default: ENV.fetch("ANALYTICS_PASSWORD") { SecureRandom.hex(32) }
end
