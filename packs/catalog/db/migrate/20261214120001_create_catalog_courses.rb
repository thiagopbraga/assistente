class CreateCatalogCourses < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_courses do |t|
      t.string :title, null: false
      t.text :description

      t.timestamps
    end

    add_index :catalog_courses, :title, unique: true
  end
end
