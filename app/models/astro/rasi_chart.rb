module Astro
  # The birth chart proper (D1): where the nine grahas and the ascendant stand in the sidereal (Lahiri)
  # zodiac at a moment and place, with whole-sign houses. Ported from vedic_calculator.py on main.
  #
  # As in the old code, Rahu is the mean node, Ketu is opposite it, and the ascendant is the tropical
  # Placidus ascendant minus the ayanamsa. Inside the polar circles Placidus fails, but the ascendant
  # is still right (SwissEphemeris.houses falls back to Porphyry for the cusps, which are not used), so
  # those births get a chart; the old code raised there. New: retrograde flags (from each body's speed)
  # and each placement's house.
  class RasiChart
    BODIES = {
      "Sun" => SwissEphemeris::SUN, "Moon" => SwissEphemeris::MOON, "Mars" => SwissEphemeris::MARS,
      "Mercury" => SwissEphemeris::MERCURY, "Jupiter" => SwissEphemeris::JUPITER, "Venus" => SwissEphemeris::VENUS,
      "Saturn" => SwissEphemeris::SATURN, "Rahu" => SwissEphemeris::MEAN_NODE
    }.freeze
    AYANAMSA = :lahiri

    # ayanamsa: degrees, without nutation. ascendant: a Placement. planets: name => Placement, for the
    # grahas in Constants::GRAHAS order and then "Ascendant", as the old code listed them. houses: 12 Houses.
    attr_reader :julian_day, :latitude, :longitude, :ayanamsa, :ascendant, :planets, :houses

    # julian_day: UT, from BirthMoment#julian_day. latitude and longitude: degrees, north and east positive.
    def initialize(julian_day:, latitude:, longitude:)
      @julian_day, @latitude, @longitude = julian_day, latitude, longitude
      @ayanamsa = SwissEphemeris.ayanamsa_ut(julian_day, mode: AYANAMSA)

      tropical_ascendant = SwissEphemeris.houses(julian_day, latitude, longitude).ascendant
      @ascendant = Placement.new(longitude: Zodiac.normalize(tropical_ascendant - ayanamsa), retrograde: nil, house: 1)
      @houses = Array.new(12) { |i| House.new(number: i + 1, sign_index: (ascendant.sign_index + i) % 12) }.freeze
      @planets = place_grahas.merge("Ascendant" => ascendant).freeze
      freeze
    end

    # The old code's ayanamsa, planets and houses, as stored in the chart JSON.
    def as_json(*)
      {
        "ayanamsa" => ayanamsa,
        "planets" => planets.transform_values(&:as_json),
        "houses" => houses.map(&:as_json)
      }
    end

    private
      def place_grahas
        positions = BODIES.transform_values { |body| SwissEphemeris.calc_ut(julian_day, body, sidereal: AYANAMSA) }
        rahu = positions.fetch("Rahu")
        longitudes = positions.transform_values(&:longitude).merge("Ketu" => Zodiac.normalize(rahu.longitude + 180))
        retrograde = positions.transform_values(&:retrograde?).merge("Ketu" => rahu.retrograde?)

        Constants::GRAHAS.to_h do |name|
          [ name, Placement.new(longitude: longitudes.fetch(name), retrograde: retrograde.fetch(name), house: house_of(longitudes.fetch(name))) ]
        end
      end

      def house_of(longitude)
        ((Zodiac.sign_index(longitude) - ascendant.sign_index) % 12) + 1
      end
  end
end
