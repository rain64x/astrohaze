require "test_helper"

# The facade end to end, from the UTC instant to what a Chart stores. The parts have their own golden
# tests; this checks they are wired together right and that the result is the old shape.
class Astro::ChartCalculatorTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort
  TOLERANCE = 0.001 # degrees, as in the RasiChart golden test

  def calculator_for(golden)
    meta = golden.fetch("meta")
    Astro::ChartCalculator.new(utc: Time.iso8601(meta.fetch("utc")), latitude: meta.fetch("latitude"), longitude: meta.fetch("longitude"))
  end

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    test "#{name}: the stored chart has the old shape and the old values" do
      golden = JSON.parse(File.read(path))
      expected = golden.fetch("chart")
      calculator = calculator_for(golden)
      actual = calculator.chart_data

      assert_equal golden.dig("meta", "jd"), calculator.rasi.julian_day
      assert_equal expected.keys, actual.keys, "same keys, same order"
      assert_equal "#{expected.fetch("birth_datetime")}Z", actual.fetch("birth_datetime")
      assert_equal expected.fetch("location"), actual.fetch("location")
      assert_in_delta expected.fetch("ayanamsa"), actual.fetch("ayanamsa"), TOLERANCE
      assert_equal expected.fetch("houses"), actual.fetch("houses")
      expected.fetch("planets").each do |planet, old|
        %w[sign nakshatra].each { |key| assert_equal old.fetch(key), actual.dig("planets", planet, key), "#{planet} #{key}" }
      end
      # The balance fix (M4-04) moves the dates; the order of the lords stays the old one.
      assert_equal expected.dig("dasha", "periods").map { it.fetch("lord") }, actual.dig("dasha", "periods").map { it.fetch("lord") }
      assert_equal expected.dig("dasha", "periods", 0, "start"), actual.dig("dasha", "periods", 0, "start")
    end

    test "#{name}: the yogas and the divisional charts follow from this chart" do
      golden = JSON.parse(File.read(path))
      calculator = calculator_for(golden)
      names = ->(yogas) { yogas.fetch("all_yogas").map { it.fetch("name") } - [ "Gaja Kesari Yoga" ] } # fixed in M4-09

      assert_equal names.(golden.fetch("yogas")), names.(calculator.yogas_data)
      golden.fetch("divisional").each do |type, old|
        charts = calculator.divisional_charts
        old.fetch("positions").each do |body, position|
          new = charts.fetch(type).positions.fetch(body)
          assert_equal position.fetch("sign"), new.sign, "#{type} #{body}" unless %w[D16 D30].include?(type) # fixed in M4-10 and M4-11
          # Each chart stretches a part to 30°, and so stretches the engines' difference with it.
          assert_in_delta position.fetch("degree"), new.degree, TOLERANCE * type.delete_prefix("D").to_i, "#{type} #{body}"
        end
      end
    end
  end

  test "a local birth goes through BirthMoment to the same chart as its UTC instant" do
    golden = JSON.parse(File.read(Rails.root.join("test/fixtures/golden/mumbai_1952.json")))
    meta = golden.fetch("meta")
    # 03:17 UTC was 08:47 in Mumbai (UTC+5:30 in 1952).
    moment = Astro::BirthMoment.new(date: Date.new(1952, 7, 9), time: "08:47", time_zone: "Asia/Kolkata")
    calculator = Astro::ChartCalculator.new(utc: moment.utc, latitude: meta.fetch("latitude"), longitude: meta.fetch("longitude"))

    assert_equal calculator_for(golden).chart_data, calculator.chart_data
  end

  test "the stored data is plain JSON: it comes back from the database unchanged" do
    calculator = Astro::ChartCalculator.new(utc: Time.utc(1985, 11, 23, 22, 41), latitude: BigDecimal("28.6139"), longitude: BigDecimal("77.209"))

    assert_equal({ "latitude" => 28.6139, "longitude" => 77.209 }, calculator.chart_data.fetch("location"))
    assert_equal calculator.chart_data, JSON.parse(calculator.chart_data.to_json)
    assert_equal calculator.yogas_data, JSON.parse(calculator.yogas_data.to_json)
  end

  test "a birth instant in any zone is taken as UTC" do
    utc = Time.utc(2001, 2, 2, 9, 5)
    in_chennai = utc.getlocal("+05:30")

    assert_equal "2001-02-02T09:05:00Z", Astro::ChartCalculator.new(utc: in_chennai, latitude: 13.0827, longitude: 80.2707).chart_data.fetch("birth_datetime")
  end
end
