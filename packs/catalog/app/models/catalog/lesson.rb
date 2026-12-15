module Catalog
  class Lesson < ApplicationRecord
    # Formato de cada linha da transcrição: [mm:ss] texto
    LINE_FORMAT = /\A\[(?<minutes>\d{1,2}):(?<seconds>\d{2})\]\s*(?<text>.+)\z/

    belongs_to :course
    has_many :materials, dependent: :destroy
    has_many :completions, class_name: "LessonCompletion", dependent: :destroy

    scope :ordered, -> { order(:position) }

    # Avisa os outros módulos quando o texto da aula muda (ou a aula some).
    after_commit :publish_content_changed, if: :content_changed?

    validates :title, presence: true
    validates :position, numericality: { only_integer: true, greater_than: 0 },
                         uniqueness: { scope: :course_id }

    def previous
      course.lessons.where(position: ...position).last
    end

    def next
      course.lessons.where(position: (position + 1)..).first
    end

    # Marca a aula como concluída para o aluno e publica o evento.
    # Devolve true na primeira vez e false se já estava concluída. Dois cliques
    # ao mesmo tempo podem passar os dois pela validação de unicidade; o índice
    # único barra o segundo com RecordNotUnique.
    def complete(student_id:)
      if completions.create(student_id:).persisted?
        Shared::EventBus.publish("catalog.lesson.completed", lesson_id: id, student_id:)
        true
      else
        false
      end
    rescue ActiveRecord::RecordNotUnique
      false
    end

    def completed_by?(student_id)
      completions.exists?(student_id:)
    end

    # O texto completo da aula: transcrição e depois os materiais, na ordem em que foram criados.
    def full_text
      parts = [ transcript.to_s.strip ]
      materials.order(:id).each { |material| parts << "Material: #{material.title}\n#{material.body.strip}" }
      parts.compact_blank.join("\n\n")
    end

    # Linhas da transcrição que têm marcação de tempo, na ordem.
    def transcript_lines
      transcript.to_s.lines.filter_map do |line|
        match = LINE_FORMAT.match(line.strip)
        next unless match

        TranscriptLine.new(
          timestamp: format("%02d:%s", match[:minutes], match[:seconds]),
          seconds: match[:minutes].to_i * 60 + match[:seconds].to_i,
          text: match[:text]
        )
      end
    end

    private
      # Título ou transcrição mudaram, ou a aula foi apagada. Mudar só a posição não conta.
      def content_changed?
        destroyed? || saved_change_to_title? || saved_change_to_transcript?
      end

      def publish_content_changed
        Shared::EventBus.publish("catalog.lesson.content_changed", lesson_id: id)
      end
  end
end
