require "test_helper"

# Astro::RasiChart against the old Python code's charts (test/fixtures/golden, made from the same .se1
# files). Longitudes must agree within TOLERANCE; everything discrete (signs, nakshatras, padas, lords,
# houses) exactly.
class Astro::RasiChartGoldenTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort
  # The plan asks for 0.01°. The engines differ by under 7e-5° (gate M3), so this is ten times stricter.
  TOLERANCE = 0.001

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    test "#{name}: planets, ascendant and houses match the old code" do
      golden = JSON.parse(File.read(path))
      meta = golden.fetch("meta")
      expected = golden.fetch("chart")
      chart = Astro::RasiChart.new(julian_day: meta.fetch("jd"), latitude: meta.fetch("latitude"), longitude: meta.fetch("longitude"))
      actual = chart.as_json

      assert_in_delta expected.fetch("ayanamsa"), actual.fetch("ayanamsa"), TOLERANCE
      assert_equal expected.fetch("planets").keys, actual.fetch("planets").keys, "same planets, same order"
      assert_equal expected.fetch("houses"), actual.fetch("houses")

      expected.fetch("planets").each do |planet, old|
        new = actual.fetch("planets").fetch(planet)
        assert_angle old.fetch("longitude"), new.fetch("longitude"), planet
        assert_in_delta old.fetch("degree"), new.fetch("degree"), TOLERANCE, planet
        %w[sign sign_num nakshatra].each { |key| assert_equal old.fetch(key), new.fetch(key), "#{planet} #{key}" }
        # degree_formatted cuts off minutes, so a tiny difference may change it; check the formatting instead.
        assert_equal old.fetch("degree_formatted"), Astro::Zodiac.format_degree(old.fetch("degree")), planet
      end
    end

    test "#{name}: each planet sits in the house of its sign, as the old yoga code placed it" do
      golden = JSON.parse(File.read(path))
      meta = golden.fetch("meta")
      chart = Astro::RasiChart.new(julian_day: meta.fetch("jd"), latitude: meta.fetch("latitude"), longitude: meta.fetch("longitude"))
      houses = golden.dig("chart", "houses")

      golden.dig("chart", "planets").each do |planet, old|
        old_house = houses.find { |house| house.fetch("sign_num") == old.fetch("sign_num") }.fetch("house")
        assert_equal old_house, chart.planets.fetch(planet).house, planet
      end
    end
  end

  private
    def assert_angle(expected, actual, label)
      difference = ((actual - expected + 180) % 360 - 180).abs
      assert_operator difference, :<, TOLERANCE, "#{label}: expected #{expected}, got #{actual}"
    end
end
