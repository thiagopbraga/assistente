module Catalog
  class Lesson < ApplicationRecord
    # Formato de cada linha da transcrição: [mm:ss] texto
    LINE_FORMAT = /\A\[(?<minutes>\d{1,2}):(?<seconds>\d{2})\]\s*(?<text>.+)\z/

    belongs_to :course
    has_many :materials, dependent: :destroy
    has_many :completions, class_name: "LessonCompletion", dependent: :destroy

    scope :ordered, -> { order(:position) }

    validates :title, presence: true
    validates :position, numericality: { only_integer: true, greater_than: 0 },
                         uniqueness: { scope: :course_id }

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
  end
end
