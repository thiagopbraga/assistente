module Catalog
  class Material < ApplicationRecord
    belongs_to :lesson

    # Enum: guarda o texto "markdown" ou "text" e cria métodos como markdown? e text?
    enum :kind, { markdown: "markdown", text: "text" }, default: "markdown", validate: true

    validates :title, :body, presence: true
  end
end
