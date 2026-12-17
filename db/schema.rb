# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_15_100001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "vector"

  create_table "analytics_events", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "lesson_id"
    t.string "student_id"
    t.bigint "message_id"
    t.jsonb "data", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lesson_id"], name: "index_analytics_events_on_lesson_id"
    t.index ["name", "occurred_at"], name: "index_analytics_events_on_name_and_occurred_at"
    t.check_constraint "name::text = ANY (ARRAY['assistant.question_asked'::character varying, 'assistant.answer_generated'::character varying, 'assistant.feedback_given'::character varying, 'catalog.lesson.completed'::character varying]::text[])", name: "analytics_events_name_tracked"
  end

  create_table "assistant_conversations", force: :cascade do |t|
    t.bigint "lesson_id", null: false
    t.string "student_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["student_id", "lesson_id"], name: "index_assistant_conversations_on_student_id_and_lesson_id", unique: true
  end

  create_table "assistant_feedbacks", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.boolean "helpful", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_assistant_feedbacks_on_message_id", unique: true
  end

  create_table "assistant_message_sources", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.integer "position", null: false
    t.bigint "lesson_id", null: false
    t.string "lesson_title", null: false
    t.integer "start_seconds"
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "lesson_url"
    t.index ["message_id", "position"], name: "index_assistant_message_sources_on_message_id_and_position", unique: true
    t.index ["message_id"], name: "index_assistant_message_sources_on_message_id"
  end

  create_table "assistant_messages", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.string "role", null: false
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "status"
    t.bigint "question_id"
    t.index ["conversation_id"], name: "index_assistant_messages_on_conversation_id"
    t.index ["question_id"], name: "index_assistant_messages_on_question_id"
    t.check_constraint "(role::text = 'user'::text) = (status IS NULL)", name: "assistant_messages_status_only_for_answers"
    t.check_constraint "role::text <> 'user'::text OR char_length(content) <= 1000", name: "assistant_messages_content_length"
    t.check_constraint "role::text = ANY (ARRAY['user'::character varying::text, 'assistant'::character varying::text])", name: "assistant_messages_role_known"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'streaming'::character varying::text, 'answered'::character varying::text, 'not_found'::character varying::text, 'failed'::character varying::text])", name: "assistant_messages_status_known"
  end

  create_table "catalog_courses", force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["title"], name: "index_catalog_courses_on_title", unique: true
  end

  create_table "catalog_lesson_completions", force: :cascade do |t|
    t.bigint "lesson_id", null: false
    t.string "student_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lesson_id", "student_id"], name: "index_catalog_lesson_completions_on_lesson_id_and_student_id", unique: true
    t.index ["lesson_id"], name: "index_catalog_lesson_completions_on_lesson_id"
    t.index ["student_id"], name: "index_catalog_lesson_completions_on_student_id"
  end

  create_table "catalog_lessons", force: :cascade do |t|
    t.bigint "course_id", null: false
    t.string "title", null: false
    t.integer "position", null: false
    t.text "transcript"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["course_id", "position"], name: "index_catalog_lessons_on_course_id_and_position", unique: true
    t.index ["course_id"], name: "index_catalog_lessons_on_course_id"
    t.check_constraint "\"position\" > 0", name: "catalog_lessons_position_positive"
  end

  create_table "catalog_materials", force: :cascade do |t|
    t.bigint "lesson_id", null: false
    t.string "title", null: false
    t.string "kind", default: "markdown", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["lesson_id"], name: "index_catalog_materials_on_lesson_id"
    t.check_constraint "kind::text = ANY (ARRAY['markdown'::character varying::text, 'text'::character varying::text])", name: "catalog_materials_kind_known"
  end

  create_table "knowledge_chunks", force: :cascade do |t|
    t.bigint "document_id", null: false
    t.integer "position", null: false
    t.text "content", null: false
    t.integer "start_seconds"
    t.integer "token_count", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.vector "embedding", limit: 768
    t.string "embedding_fingerprint"
    t.virtual "content_tsv", type: :tsvector, as: "to_tsvector('portuguese'::regconfig, content)", stored: true
    t.index ["content_tsv"], name: "index_knowledge_chunks_on_content_tsv", using: :gin
    t.index ["document_id", "position"], name: "index_knowledge_chunks_on_document_id_and_position", unique: true
    t.index ["document_id"], name: "index_knowledge_chunks_on_document_id"
    t.index ["embedding"], name: "index_knowledge_chunks_on_embedding", opclass: :vector_cosine_ops, using: :hnsw
    t.check_constraint "(embedding IS NULL) = (embedding_fingerprint IS NULL)", name: "knowledge_chunks_embedding_with_fingerprint"
    t.check_constraint "\"position\" >= 0", name: "knowledge_chunks_position_not_negative"
    t.check_constraint "start_seconds >= 0", name: "knowledge_chunks_start_seconds_not_negative"
    t.check_constraint "token_count > 0", name: "knowledge_chunks_token_count_positive"
  end

  create_table "knowledge_documents", force: :cascade do |t|
    t.bigint "lesson_id", null: false
    t.bigint "course_id", null: false
    t.string "title", null: false
    t.text "content", null: false
    t.string "content_hash", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["course_id"], name: "index_knowledge_documents_on_course_id"
    t.index ["lesson_id"], name: "index_knowledge_documents_on_lesson_id", unique: true
  end

  add_foreign_key "assistant_feedbacks", "assistant_messages", column: "message_id", on_delete: :cascade
  add_foreign_key "assistant_message_sources", "assistant_messages", column: "message_id"
  add_foreign_key "assistant_messages", "assistant_conversations", column: "conversation_id"
  add_foreign_key "assistant_messages", "assistant_messages", column: "question_id", on_delete: :nullify
  add_foreign_key "catalog_lesson_completions", "catalog_lessons", column: "lesson_id"
  add_foreign_key "catalog_lessons", "catalog_courses", column: "course_id"
  add_foreign_key "catalog_materials", "catalog_lessons", column: "lesson_id"
  add_foreign_key "knowledge_chunks", "knowledge_documents", column: "document_id"
end
