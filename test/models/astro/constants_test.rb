require "test_helper"

class Astro::ConstantsTest < ActiveSupport::TestCase
  include Astro::Constants

  GOLDEN = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort.map { |path| JSON.parse(File.read(path)) }

  test "twelve signs, twenty-seven nakshatras and nine lords, in the old code's order" do
    assert_equal 12, SIGNS.size
    assert_equal %w[Aries Cancer Libra Capricorn], SIGNS.values_at(0, 3, 6, 9)
    assert_equal 27, NAKSHATRAS.size
    assert_equal [ "Ashwini", "Purva Phalguni", "Revati" ], NAKSHATRAS.values_at(0, 10, 26)
    assert_equal %w[Ketu Venus Sun Moon Mars Rahu Jupiter Saturn Mercury], NAKSHATRA_LORDS
    assert_equal %w[Sun Moon Mars Mercury Jupiter Venus Saturn Rahu Ketu], GRAHAS
  end

  test "a nakshatra spans 13°20' and a pada a quarter of that" do
    assert_in_delta 13 + (20 / 60.0), NAKSHATRA_SPAN, 1e-12
    assert_in_delta NAKSHATRA_SPAN / 4, PADA_SPAN, 1e-12
  end

  test "the Vimshottari years add up to 120, one period for each lord" do
    assert_equal NAKSHATRA_LORDS.sort, DASHA_YEARS.keys.sort
    assert_equal 120, DASHA_YEARS.values.sum
    assert_equal 20, DASHA_YEARS["Venus"]
  end

  test "each planet is debilitated in the sign opposite its exaltation" do
    assert_equal GRAHAS.sort, EXALTATION.keys.sort
    assert_equal GRAHAS.sort, DEBILITATION.keys.sort
    GRAHAS.each do |planet|
      assert_equal (SIGNS.index(EXALTATION[planet]) + 6) % 12, SIGNS.index(DEBILITATION[planet]), planet
    end
  end

  test "every sign has exactly one lord, and the nodes own none" do
    assert_equal SIGNS, SIGN_LORDS.keys
    assert_equal SIGNS.sort, OWN_SIGNS.values.flatten.sort
    assert_empty OWN_SIGNS["Rahu"] + OWN_SIGNS["Ketu"]
    assert_equal %w[Mars Venus Mercury Moon Sun Mercury Venus Mars Jupiter Saturn Saturn Jupiter], SIGN_LORDS.values
  end

  test "the tables are frozen" do
    [ SIGNS, NAKSHATRAS, NAKSHATRA_LORDS, GRAHAS, DASHA_YEARS, EXALTATION, DEBILITATION, OWN_SIGNS, SIGN_LORDS ].each do |table|
      assert_predicate table, :frozen?
    end
    assert OWN_SIGNS.values.all?(&:frozen?)
  end

  test "the old code's charts use the same names, numbers and lords" do
    GOLDEN.each do |golden|
      golden.fetch("chart").fetch("planets").each do |planet, data|
        label = "#{golden.dig("meta", "name")} #{planet}"
        nakshatra = data.fetch("nakshatra")
        assert_equal SIGNS[data.fetch("sign_num") - 1], data.fetch("sign"), label
        assert_equal NAKSHATRAS[nakshatra.fetch("nakshatra_num") - 1], nakshatra.fetch("nakshatra"), label
        assert_equal NAKSHATRA_LORDS[(nakshatra.fetch("nakshatra_num") - 1) % 9], nakshatra.fetch("lord"), label
      end

      golden.dig("chart", "dasha", "periods").each do |period|
        assert_equal DASHA_YEARS.fetch(period.fetch("lord")), period.fetch("years")
      end
    end
  end
end
