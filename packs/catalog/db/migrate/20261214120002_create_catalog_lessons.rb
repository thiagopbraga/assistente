class CreateCatalogLessons < ActiveRecord::Migration[8.1]
  def change
    create_table :catalog_lessons do |t|
      t.references :course, null: false, foreign_key: { to_table: :catalog_courses }
      t.string :title, null: false
      t.integer :position, null: false
      t.text :transcript

      t.timestamps

      t.check_constraint "position > 0", name: "catalog_lessons_position_positive"
    end

    add_index :catalog_lessons, %i[course_id position], unique: true
  end
end
