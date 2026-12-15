module Assistant
  class Engine < ::Rails::Engine
    # Tudo do módulo vive dentro do namespace Assistant (classes, rotas, helpers, tabelas).
    isolate_namespace Assistant

    # As migrations ficam dentro do módulo, mas rodam junto com as do app (bin/rails db:migrate).
    initializer "assistant.migrations" do |app|
      app.config.paths["db/migrate"].concat(config.paths["db/migrate"].expanded)
    end

    # O JavaScript (Stimulus) do módulo também mora dentro dele.
    # `before: "importmap"` faz o importmap do app ler o config/importmap.rb do módulo.
    initializer "assistant.importmap", before: "importmap" do |app|
      app.config.importmap.paths << root.join("config/importmap.rb")
      app.config.importmap.cache_sweepers << root.join("app/javascript")
    end

    initializer "assistant.assets" do |app|
      app.config.assets.paths << root.join("app/javascript")
    end
  end
end
