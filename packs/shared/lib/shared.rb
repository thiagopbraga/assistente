require "shared/events"
require "shared/event_bus"
require "shared/student_identity"

# Infraestrutura compartilhada entre os módulos.
# Regra: aqui NÃO entra regra de negócio. Se dois módulos dividem lógica de
# negócio, é sinal de que a fronteira entre eles está errada.
module Shared
end
