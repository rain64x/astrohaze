require "test_helper"

class Astro::TimeZonesTest < ActiveSupport::TestCase
  def suggest(latitude, longitude, country_code = nil)
    Astro::TimeZones.suggest(latitude:, longitude:, country_code:)
  end

  test "a country with one time zone gets it wherever the place is" do
    assert_equal "Asia/Kolkata", suggest(19.0760, 72.8777, "IN") # Mumbai, far from Kolkata
    assert_equal "Asia/Kolkata", suggest(9.9312, 76.2673, "in") # Kochi; Nominatim gives lower case
    assert_equal "Asia/Tokyo", suggest(43.0618, 141.3545, "JP") # Sapporo
  end

  test "a country with several picks the zone whose main city is nearest" do
    assert_equal "America/New_York", suggest(40.7128, -74.0060, "US")
    assert_equal "America/Los_Angeles", suggest(37.7749, -122.4194, "US") # San Francisco
    assert_equal "Australia/Perth", suggest(-31.9505, 115.8605, "AU")
    assert_equal "Australia/Sydney", suggest(-33.8688, 151.2093, "AU")
  end

  test "without a known country it picks the nearest zone anywhere" do
    assert_equal "Europe/London", suggest(51.5072, -0.1276)
    assert_equal "America/Argentina/Buenos_Aires", suggest(-34.6037, -58.3816, "XX")
  end

  test "a country whose zone tzdata merged into another's still gets its own, with its own history" do
    assert_equal "Atlantic/Reykjavik", suggest(64.1466, -21.9426, "IS") # not Africa/Abidjan
    assert_equal "Europe/Oslo", suggest(59.9139, 10.7522, "NO") # not Europe/Berlin
    assert_equal "Europe/Amsterdam", suggest(52.3676, 4.9041, "NL") # not Europe/Brussels
    assert_equal "Asia/Kuala_Lumpur", suggest(3.1390, 101.6869, "MY") # not Asia/Singapore
  end

  test "every zone it can suggest is one BirthMoment accepts" do
    Astro::TimeZones.zones.map(&:identifier).uniq.each do |zone|
      assert Astro::BirthMoment.new(date: Date.new(1977, 12, 21), time: "12:00", time_zone: zone), zone
    end
  end

  test "refuses places that are not on Earth" do
    assert_raises(ArgumentError) { suggest(91, 0) }
    assert_raises(ArgumentError) { suggest(0, Float::NAN) }
    assert_raises(ArgumentError) { suggest(nil, 0) }
  end
end
