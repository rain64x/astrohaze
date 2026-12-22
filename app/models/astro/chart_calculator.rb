module Astro
  # One birth worked out in full: the rasi chart, the Vimshottari dasha and the yogas. chart_data and
  # yogas_data are what a Chart stores (jsonb), in the old app's shape; divisional charts are worked out
  # from the stored longitudes when shown (DivisionalCharts), as the old app did.
  class ChartCalculator
    # Stored in charts.calc_version (M5). Raise it when a change alters what is stored for the same birth,
    # so the charts made before it can be found and recalculated.
    VERSION = 1

    attr_reader :utc, :latitude, :longitude, :rasi, :dasha, :yogas

    # utc: the birth instant, such as BirthMoment#utc. latitude and longitude: degrees, north and east
    # positive; a BigDecimal from a decimal column is fine.
    def initialize(utc:, latitude:, longitude:)
      @utc = utc.getutc
      @latitude, @longitude = Float(latitude), Float(longitude)
      @rasi = RasiChart.new(julian_day: BirthMoment.julian_day(@utc), latitude: @latitude, longitude: @longitude)
      @dasha = Vimshottari.new(birth: @utc, moon_longitude: rasi.planets.fetch("Moon").longitude)
      @yogas = YogaDetector.new(rasi)
      freeze
    end

    # birth_datetime, location, ayanamsa, planets, houses and dasha, in the old order. birth_datetime
    # now ends in "Z"; the old code wrote the same UTC time without a zone.
    def chart_data
      { "birth_datetime" => utc.iso8601, "location" => { "latitude" => latitude, "longitude" => longitude } }
        .merge(rasi.as_json, "dasha" => dasha.as_json)
    end

    def yogas_data
      yogas.as_json
    end

    # type => DivisionalCharts::Chart, for the planets and the ascendant.
    def divisional_charts(types = DivisionalCharts::TYPES.keys)
      DivisionalCharts.all(rasi.planets.transform_values(&:longitude), types)
    end
  end
end
