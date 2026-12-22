require "test_helper"

class Astro::YogaDetectorTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort

  # A made-up chart: the given longitudes (degrees, by planet), whole-sign houses from the ascendant.
  Chart = Data.define(:planets, :houses)
  DEFAULTS = { "Sun" => 100.0, "Moon" => 200.0, "Mars" => 300.0, "Mercury" => 120.0, "Jupiter" => 50.0,
               "Venus" => 150.0, "Saturn" => 250.0, "Rahu" => 20.0 }.freeze

  def chart_with(ascendant: 0.0, **longitudes)
    longitudes = DEFAULTS.merge(longitudes.transform_keys(&:to_s))
    longitudes["Ketu"] = (longitudes.fetch("Rahu") + 180) % 360
    first = Astro::Zodiac.sign_index(ascendant)
    house = ->(longitude) { ((Astro::Zodiac.sign_index(longitude) - first) % 12) + 1 }
    planets = Astro::Constants::GRAHAS.to_h do |name|
      [ name, Astro::Placement.new(longitude: longitudes.fetch(name), retrograde: false, house: house.(longitudes.fetch(name))) ]
    end
    planets["Ascendant"] = Astro::Placement.new(longitude: ascendant, retrograde: nil, house: 1)
    Chart.new(planets:, houses: Array.new(12) { |i| Astro::House.new(number: i + 1, sign_index: (first + i) % 12) })
  end

  def yoga(name, chart)
    Astro::YogaDetector.new(chart).yogas.find { it.name == name }
  end

  def detector_for(golden)
    meta = golden.fetch("meta")
    Astro::YogaDetector.new(Astro::RasiChart.new(julian_day: meta.fetch("jd"), latitude: meta.fetch("latitude"), longitude: meta.fetch("longitude")))
  end

  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    test "#{name}: the yogas match the old code" do
      golden = JSON.parse(File.read(path))

      assert_equal golden.fetch("yogas"), detector_for(golden).as_json
    end
  end

  test "the golden births cover all seven yoga families" do
    names = FIXTURES.flat_map { |path| detector_for(JSON.parse(File.read(path))).yogas.map(&:name) }.uniq
    families = {
      "Raja" => [ "Raja Yoga" ], "Dhana" => [ "Dhana Yoga" ], "Gaja Kesari" => [ "Gaja Kesari Yoga" ],
      "Pancha Mahapurusha" => Astro::YogaDetector::MAHAPURUSHAS.values.map(&:first),
      "Neecha Bhanga" => [ "Neecha Bhanga Raja Yoga" ], "Budhaditya" => [ "Budhaditya Yoga" ],
      "Chandra Mangala" => [ "Chandra Mangala Yoga" ]
    }

    families.each { |family, members| assert (names & members).any?, "no #{family} yoga in any golden birth" }
  end

  test "Mercury within 3° of the Sun is combust, also across 0° Aries" do
    assert_equal "Weak (Combust)", yoga("Budhaditya Yoga", chart_with(Sun: 359.0, Mercury: 1.0)).strength
    assert_equal "Weak (Combust)", yoga("Budhaditya Yoga", chart_with(Sun: 1.0, Mercury: 359.0)).strength
    assert_equal "Weak (Combust)", yoga("Budhaditya Yoga", chart_with(Sun: 100.0, Mercury: 102.9)).strength
    assert_equal "Moderate", yoga("Budhaditya Yoga", chart_with(Sun: 100.0, Mercury: 103.1)).strength
    assert_equal "Moderate", yoga("Budhaditya Yoga", chart_with(Sun: 350.0, Mercury: 4.0)).strength # 14° apart
    assert_nil yoga("Budhaditya Yoga", chart_with(Sun: 350.0, Mercury: 6.0)) # 16° apart
  end

  test "every yoga lands in its category, and the counts agree" do
    json = detector_for(JSON.parse(File.read(FIXTURES.first))).as_json

    assert_equal Astro::YogaDetector::CATEGORIES, json.fetch("by_category").keys
    assert_equal json.fetch("total_yogas"), json.fetch("by_category").values.sum(&:size)
  end
end
