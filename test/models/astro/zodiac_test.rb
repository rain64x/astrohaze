require "test_helper"

class Astro::ZodiacTest < ActiveSupport::TestCase
  test "signs and degrees within them" do
    assert_equal 0, Astro::Zodiac.sign_index(0)
    assert_equal 0, Astro::Zodiac.sign_index(29.999999)
    assert_equal 1, Astro::Zodiac.sign_index(30)
    assert_equal 11, Astro::Zodiac.sign_index(359.999999)
    assert_in_delta 15.5, Astro::Zodiac.degree_in_sign(345.5), 1e-12
  end

  test "longitudes are reduced to 0 up to but not including 360" do
    assert_equal 10.0, Astro::Zodiac.normalize(370.0)
    assert_equal 350.0, Astro::Zodiac.normalize(-10.0)
    # Float modulo turns a tiny negative number into 360.0, which would be a thirteenth sign.
    assert_equal 0.0, Astro::Zodiac.normalize(-1e-20)
    assert_equal 0, Astro::Zodiac.sign_index(-1e-20)
  end

  test "degrees are formatted like the old code: whole degrees and minutes, cut off, not padded" do
    assert_equal "8°4'", Astro::Zodiac.format_degree(8.0833)
    assert_equal "0°0'", Astro::Zodiac.format_degree(0.0)
    assert_equal "29°59'", Astro::Zodiac.format_degree(29.99999)
  end
end
