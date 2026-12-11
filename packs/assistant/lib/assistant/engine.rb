module Assistant
  class Engine < ::Rails::Engine
    # Tudo do módulo vive dentro do namespace Assistant (classes, rotas, helpers, tabelas).
    isolate_namespace Assistant

    # As migrations ficam dentro do módulo, mas rodam junto com as do app (bin/rails db:migrate).
    initializer "assistant.migrations" do |app|
      app.config.paths["db/migrate"].concat(config.paths["db/migrate"].expanded)
    end
  end
end
