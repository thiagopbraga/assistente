module Knowledge
  # Base dos jobs do módulo. Não herda do ApplicationJob do app de propósito:
  # um módulo não deve depender de classes do app.
  class ApplicationJob < ActiveJob::Base
  end
end
