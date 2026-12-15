module Analytics
  module MetricsHelper
    # 0.4567 -> "45,7%"; nil -> "—" (sem dados ainda).
    def percent(value)
      value.nil? ? "—" : number_to_percentage(value * 100, precision: 1, separator: ",")
    end

    # 1234 -> "1,2 s"; nil -> "—".
    def seconds(milliseconds)
      milliseconds.nil? ? "—" : "#{number_with_precision(milliseconds / 1000.0, precision: 1, separator: ',')} s"
    end
  end
end
