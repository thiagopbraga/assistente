class CreateCatalogMaterials < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_materials do |t|
      t.references :lesson, null: false, foreign_key: { to_table: :catalog_lessons }
      t.string :title, null: false
      t.string :kind, null: false, default: "markdown"
      t.text :body, null: false

      t.timestamps

      t.check_constraint "kind IN ('markdown', 'text')", name: "catalog_materials_kind_known"
    end
  end
end
