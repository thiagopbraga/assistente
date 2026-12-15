class CreateCatalogLessonCompletions < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_lesson_completions do |t|
      t.references :lesson, null: false, foreign_key: { to_table: :catalog_lessons }
      # Identificador anônimo do aluno (UUID). Texto simples, sem chave estrangeira:
      # não existe tabela de alunos neste projeto.
      t.string :student_id, null: false
      t.datetime :completed_at, null: false

      t.timestamps
    end

    add_index :catalog_lesson_completions, %i[lesson_id student_id], unique: true
    add_index :catalog_lesson_completions, :student_id
  end
end
