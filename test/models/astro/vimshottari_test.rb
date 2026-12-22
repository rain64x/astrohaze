require "test_helper"

class Astro::VimshottariTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    test "#{name}: the mahadashas match the old code" do
      golden = JSON.parse(File.read(path))
      moon = golden.dig("chart", "planets", "Moon", "longitude")
      dasha = Astro::Vimshottari.new(birth: Time.iso8601(golden.dig("meta", "utc")), moon_longitude: moon)

      assert_equal golden.dig("chart", "dasha"), dasha.as_json
    end
  end

  test "the periods start with the lord of the Moon's nakshatra and follow the Vimshottari order" do
    moon = 44.0 # Rohini, lord Moon
    dasha = Astro::Vimshottari.new(birth: Time.utc(2000, 1, 1, 12), moon_longitude: moon)

    assert_equal %w[Moon Mars Rahu Jupiter Saturn Mercury Ketu Venus Sun], dasha.mahadashas.map(&:lord)
  end

  test "the periods follow each other and add up to 120 years of 365.25 days" do
    birth = Time.utc(1985, 11, 23, 22, 41)
    periods = Astro::Vimshottari.new(birth:, moon_longitude: 100.0).mahadashas

    assert_equal birth, periods.first.starts_at
    periods.each_cons(2) { |previous, period| assert_equal previous.ends_at, period.starts_at }
    assert_equal birth + (120 * 365.25 * 86_400), periods.last.ends_at
    assert periods.all? { |period| period.ends_at - period.starts_at == period.years * 365.25 * 86_400 }
  end

  test "dates are UTC calendar dates" do
    period = Astro::Vimshottari.new(birth: Time.new(2000, 1, 1, 3, 0, 0, "+05:30"), moon_longitude: 0.0).mahadashas.first

    assert_equal "1999-12-31", period.as_json.fetch("start")
  end
end
