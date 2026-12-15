module Catalog
  # Uma linha da transcrição já "entendida": "[02:05] texto" vira
  # TranscriptLine(timestamp: "02:05", seconds: 125, text: "texto").
  TranscriptLine = Data.define(:timestamp, :seconds, :text)
end
