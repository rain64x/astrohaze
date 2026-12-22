require "test_helper"

class Astro::YogaDetectorTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort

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

  test "every yoga lands in its category, and the counts agree" do
    json = detector_for(JSON.parse(File.read(FIXTURES.first))).as_json

    assert_equal Astro::YogaDetector::CATEGORIES, json.fetch("by_category").keys
    assert_equal json.fetch("total_yogas"), json.fetch("by_category").values.sum(&:size)
  end
end
