module Astro
  # The nakshatra (lunar mansion, 13°20' each) a sidereal longitude falls in, its pada (quarter, 1 to 4)
  # and its lord. number counts from 1 for Ashwini.
  Nakshatra = Data.define(:name, :number, :pada, :lord) do
    def self.at(longitude)
      longitude = Zodiac.normalize(longitude)
      # min: rounding must never give a 28th nakshatra or a fifth pada.
      index = [ (longitude / Constants::NAKSHATRA_SPAN).floor, 26 ].min
      quarter = [ ((longitude % Constants::NAKSHATRA_SPAN) / Constants::PADA_SPAN).floor, 3 ].min
      new(name: Constants::NAKSHATRAS[index], number: index + 1, pada: quarter + 1, lord: Constants::NAKSHATRA_LORDS[index % 9])
    end

    # The old code's shape, as stored in the chart JSON.
    def as_json(*)
      { "nakshatra" => name, "nakshatra_num" => number, "pada" => pada, "lord" => lord }
    end
  end
end
