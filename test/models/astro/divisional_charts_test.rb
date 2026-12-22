require "test_helper"

class Astro::DivisionalChartsTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    # Fed the fixture's own longitudes, so this checks the division rules apart from the ephemeris. The
    # arithmetic is the same IEEE arithmetic as Python's, so even the degrees match to the last bit.
    test "#{name}: every divisional chart matches the old code exactly" do
      golden = JSON.parse(File.read(path))
      longitudes = golden.dig("chart", "planets").transform_values { it.fetch("longitude") }

      assert_equal golden.fetch("divisional"), Astro::DivisionalCharts.all(longitudes).transform_values(&:as_json)
    end
  end

  def place(type, longitude)
    position = Astro::DivisionalCharts.position(type, longitude)
    [ position.sign, position.degree.round(6) ]
  end

  # Worked by hand from the rules in the comments of DivisionalCharts::FIRST_PART.
  test "navamsa: movable signs count from themselves, fixed from the 9th, dual from the 5th" do
    assert_equal [ "Aries", 3.0 ], place("D9", 1.0 / 3)       # Aries 0°20': 1st part from Aries
    assert_equal [ "Taurus", 15.0 ], place("D9", 45.0)        # Taurus 15°: 5th part from Capricorn
    assert_equal [ "Aries", 9.0 ], place("D9", 121.0)         # Leo 1°: 1st part from Aries
    assert_equal [ "Gemini", 21.0 ], place("D9", 89.0)        # Gemini 29°: 9th part from Libra
  end

  test "saptamsa and dasamsa: odd signs count from themselves, even from the 7th and the 9th" do
    assert_equal [ "Gemini", 7.0 ], place("D7", 1.0 + (30.0 / 7 * 2))      # Aries, 3rd part
    assert_equal [ "Sagittarius", 5.0 ], place("D7", 35.0)                 # Taurus 5°: 2nd part from Scorpio
    assert_equal [ "Aquarius", 10.0 ], place("D10", 34.0)                  # Taurus 4°: 2nd part from Capricorn
    assert_equal [ "Sagittarius", 15.0 ], place("D10", 133.5)              # Leo 13°30': 5th part from Leo
  end

  test "dwadasamsa, vimsamsa, chaturvimsamsa and shashtiamsa" do
    assert_equal [ "Aquarius", 18.0 ], place("D12", 359.0)    # Pisces 29°: 12th part from Pisces
    assert_equal [ "Taurus", 10.0 ], place("D20", 92.0)       # Cancer (movable) 2°: 2nd part from Aries
    assert_equal [ "Capricorn", 10.0 ], place("D20", 212.0)   # Scorpio (fixed) 2°: 2nd part from Sagittarius
    assert_equal [ "Leo", 12.0 ], place("D24", 60.5)          # Gemini 0°30': 1st part from Leo
    assert_equal [ "Cancer", 12.0 ], place("D24", 90.5)       # Cancer 0°30': 1st part from Cancer
    assert_equal [ "Taurus", 15.0 ], place("D60", 0.75)       # Aries 0°45': 2nd part from Aries
  end

  test "D1 is the birth chart itself" do
    assert_equal [ "Pisces", 29.5 ], place("D1", 359.5)
    assert_equal [ "Aries", 0.0 ], place("D1", 360.0)
  end

  test "a chart keeps the bodies in the order given, with the old name and signification" do
    chart = Astro::DivisionalCharts.chart("D9", { "Moon" => 45.0, "Ascendant" => 121.0 })

    assert_equal %w[Moon Ascendant], chart.positions.keys
    assert_equal({ "chart_type" => "D9", "name" => "Navamsa", "signification" => "Spouse, dharma, fortune" },
      chart.as_json.except("positions"))
    assert_equal({ "sign" => "Aries", "sign_num" => 1, "degree" => 9.0, "degree_formatted" => "9°0'" },
      chart.as_json.dig("positions", "Ascendant"))
  end

  test "an unknown chart type is refused" do
    error = assert_raises(ArgumentError) { Astro::DivisionalCharts.chart("D2", { "Sun" => 10.0 }) }
    assert_match(/unknown divisional chart "D2"; known: D1, D7, D9/, error.message)
    assert_raises(ArgumentError) { Astro::DivisionalCharts.position("D27", 10.0) }
  end
end
