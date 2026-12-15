class AddLessonUrlToAssistantMessageSources < ActiveRecord::Migration[8.1]
  # O link da fonte é gravado junto com a cópia da citação, na hora da resposta:
  # mostrar a conversa não precisa consultar o catálogo fonte por fonte.
  # Fica vazio quando a aula não existia mais no catálogo na hora da resposta.
  def change
    add_column :assistant_message_sources, :lesson_url, :string
  end
end
