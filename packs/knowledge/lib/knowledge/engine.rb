module Knowledge
  class Engine < ::Rails::Engine
    # Tudo do módulo vive dentro do namespace Knowledge (classes, rotas, helpers, tabelas).
    isolate_namespace Knowledge

    # As migrations ficam dentro do módulo, mas rodam junto com as do app (bin/rails db:migrate).
    initializer "knowledge.migrations" do |app|
      app.config.paths["db/migrate"].concat(config.paths["db/migrate"].expanded)
    end
  end
end
