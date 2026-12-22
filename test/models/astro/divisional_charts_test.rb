require "test_helper"

class Astro::DivisionalChartsTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort
  # Charts whose signs the old code got wrong, fixed since; their degrees are still the old ones.
  FIXED_SIGNS = %w[D16 D30].freeze

  def without_fixed_signs(charts)
    charts.to_h do |type, chart|
      next [ type, chart ] unless FIXED_SIGNS.include?(type)

      [ type, chart.merge("positions" => chart.fetch("positions").transform_values { it.except("sign", "sign_num") }) ]
    end
  end

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    # Fed the fixture's own longitudes, so this checks the division rules apart from the ephemeris. The
    # arithmetic is the same IEEE arithmetic as Python's, so even the degrees match to the last bit.
    test "#{name}: every divisional chart matches the old code exactly, apart from the fixed signs" do
      golden = JSON.parse(File.read(path))
      longitudes = golden.dig("chart", "planets").transform_values { it.fetch("longitude") }
      actual = Astro::DivisionalCharts.all(longitudes).transform_values(&:as_json)

      assert_equal without_fixed_signs(golden.fetch("divisional")), without_fixed_signs(actual)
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

  test "shodasamsa: movable signs count from Aries, fixed from Leo, dual from Sagittarius" do
    assert_equal [ "Aries", 16.0 ], place("D16", 91.0)          # Cancer 1°: 1st part from Aries (old code: Cancer)
    assert_equal [ "Gemini", 20.0 ], place("D16", 5.0)          # Aries 5°: 3rd part from Aries (the one sign the old code got right)
    assert_equal [ "Leo", 16.0 ], place("D16", 31.0)            # Taurus 1°: 1st part from Leo (old code: Virgo)
    assert_equal [ "Aries", 8.0 ], place("D16", 248.0)          # Sagittarius 8°: 5th part from Sagittarius (old code: Sagittarius)
    assert_equal [ "Pisces", 22.0 ], place("D16", 359.5)        # Pisces 29°30': 16th part from Sagittarius (old code: Aquarius)
  end

  test "trimsamsa: each band goes to its ruler's sign, the odd one in odd signs and the even one in even signs" do
    # Gemini (odd): Mars, Saturn, Jupiter, Mercury, Venus. The old code counted on from Gemini instead.
    assert_equal %w[Aries Aquarius Sagittarius Gemini Libra], [ 64.0, 69.0, 77.0, 84.0, 89.0 ].map { place("D30", it).first }
    # Cancer (even): Venus, Mercury, Jupiter, Saturn, Mars.
    assert_equal %w[Taurus Virgo Pisces Capricorn Scorpio], [ 94.0, 101.0, 109.0, 114.0, 119.0 ].map { place("D30", it).first }
    # The bands end where the old code had them.
    assert_equal %w[Aries Aquarius Aquarius Sagittarius Sagittarius Gemini Gemini Libra],
      [ 64.999, 65.0, 69.999, 70.0, 77.999, 78.0, 84.999, 85.0 ].map { place("D30", it).first }
    assert_equal %w[Taurus Virgo Virgo Pisces Pisces Capricorn Capricorn Scorpio],
      [ 94.999, 95.0, 101.999, 102.0, 109.999, 110.0, 114.999, 115.0 ].map { place("D30", it).first }
    assert_equal [ "Aries", 15.0 ], place("D30", 2.5) # the old degree: the fraction of a degree times 30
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
