require "test_helper"

class Astro::NakshatraTest < ActiveSupport::TestCase
  test "the first and the last nakshatra" do
    assert_equal Astro::Nakshatra.new(name: "Ashwini", number: 1, pada: 1, lord: "Ketu"), Astro::Nakshatra.at(0)
    assert_equal Astro::Nakshatra.new(name: "Revati", number: 27, pada: 4, lord: "Mercury"), Astro::Nakshatra.at(359.9999)
  end

  test "padas are quarters of 3°20'" do
    assert_equal [ 1, 2, 3, 4 ], [ 0, 3.34, 6.67, 13.33 ].map { |longitude| Astro::Nakshatra.at(longitude).pada }
    assert_equal [ "Bharani", 1 ], Astro::Nakshatra.at(13.34).then { [ it.name, it.pada ] }
  end

  test "the lords repeat every nine nakshatras" do
    assert_equal "Ketu", Astro::Nakshatra.at(9 * Astro::Constants::NAKSHATRA_SPAN + 1).lord # Magha
    assert_equal "Venus", Astro::Nakshatra.at(19 * Astro::Constants::NAKSHATRA_SPAN + 1).lord # Purva Ashadha
  end

  test "its stored shape is the old code's" do
    assert_equal({ "nakshatra" => "Rohini", "nakshatra_num" => 4, "pada" => 2, "lord" => "Moon" }, Astro::Nakshatra.at(44).as_json)
  end
end
