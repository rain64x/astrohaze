require "test_helper"

# The FFI layer against the old Python code's numbers (test/fixtures/golden, made by
# script/generate_golden.py from the same .se1 files). The domain port in M4 checks the rest of each
# fixture; this only checks the positions it is built on.
class SwissEphemerisGoldenTest < ActiveSupport::TestCase
  FIXTURES = Dir[File.expand_path("../fixtures/golden/*.json", __dir__)].sort
  BODIES = {
    "Sun" => SwissEphemeris::SUN, "Moon" => SwissEphemeris::MOON, "Mars" => SwissEphemeris::MARS,
    "Mercury" => SwissEphemeris::MERCURY, "Jupiter" => SwissEphemeris::JUPITER, "Venus" => SwissEphemeris::VENUS,
    "Saturn" => SwissEphemeris::SATURN, "Rahu" => SwissEphemeris::MEAN_NODE
  }.freeze
  # Both sides read the same data files, so they agree far more closely than this.
  TOLERANCE = 0.001

  test "there is a golden fixture for each birth" do
    assert_equal 10, FIXTURES.size
  end

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    test "#{name} matches the old code's positions" do
      golden = JSON.parse(File.read(path))
      meta = golden.fetch("meta")
      planets = golden.fetch("chart").fetch("planets")
      utc = Time.iso8601(meta.fetch("utc"))
      jd = SwissEphemeris.julday(utc.year, utc.month, utc.day, utc.hour + (utc.min / 60.0) + (utc.sec / 3600.0))

      assert_in_delta meta.fetch("jd"), jd, 1e-9

      BODIES.each do |planet, body|
        position = SwissEphemeris.calc_ut(jd, body, sidereal: :lahiri)
        assert_not position.moshier?
        assert_angle planets.fetch(planet).fetch("longitude"), position.longitude, planet
      end
      rahu = SwissEphemeris.calc_ut(jd, SwissEphemeris::MEAN_NODE, sidereal: :lahiri).longitude
      assert_angle planets.fetch("Ketu").fetch("longitude"), (rahu + 180) % 360, "Ketu"

      # The old code takes the tropical Placidus ascendant and subtracts the ayanamsa.
      ayanamsa = SwissEphemeris.ayanamsa_ut(jd)
      ascendant = (SwissEphemeris.houses(jd, meta.fetch("latitude"), meta.fetch("longitude")).ascendant - ayanamsa) % 360
      assert_in_delta golden.fetch("chart").fetch("ayanamsa"), ayanamsa, TOLERANCE
      assert_angle planets.fetch("Ascendant").fetch("longitude"), ascendant, "Ascendant"
    end
  end

  private
    def assert_angle(expected, actual, label)
      difference = ((actual - expected + 180) % 360 - 180).abs
      assert_operator difference, :<, TOLERANCE, "#{label}: expected #{expected}, got #{actual}"
    end
end
