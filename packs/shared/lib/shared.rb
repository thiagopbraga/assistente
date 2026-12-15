require "shared/events"
require "shared/event_bus"

# Infraestrutura compartilhada entre os módulos.
# Regra: aqui NÃO entra regra de negócio. Se dois módulos dividem lógica de
# negócio, é sinal de que a fronteira entre eles está errada.
module Shared
end
