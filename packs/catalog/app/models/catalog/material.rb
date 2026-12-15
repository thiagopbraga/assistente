module Catalog
  class Material < ApplicationRecord
    belongs_to :lesson

    enum :kind, { markdown: "markdown", text: "text" }, default: "markdown", validate: true

    validates :title, :body, presence: true
  end
end
