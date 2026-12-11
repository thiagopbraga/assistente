module Analytics
  class Engine < ::Rails::Engine
    # Tudo do módulo vive dentro do namespace Analytics (classes, rotas, helpers, tabelas).
    isolate_namespace Analytics

    # As migrations ficam dentro do módulo, mas rodam junto com as do app (bin/rails db:migrate).
    initializer "analytics.migrations" do |app|
      app.config.paths["db/migrate"].concat(config.paths["db/migrate"].expanded)
    end
  end
end
