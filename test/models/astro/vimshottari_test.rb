require "test_helper"

class Astro::VimshottariTest < ActiveSupport::TestCase
  FIXTURES = Dir[Rails.root.join("test/fixtures/golden/*.json")].sort
  BIRTH = Time.utc(2000, 1, 1, 12)

  def dasha(moon_longitude, birth = BIRTH)
    Astro::Vimshottari.new(birth:, moon_longitude:)
  end

  # The old code ran the first period in full from birth (M4-04 fixed that), so only the lords, their
  # years and the first start still match it; the dates are checked by the hand-worked cases below.
  FIXTURES.each do |path|
    name = File.basename(path, ".json")

    test "#{name}: the same lords and years as the old code, from the same birth date" do
      golden = JSON.parse(File.read(path))
      old = golden.dig("chart", "dasha", "periods")
      new = dasha(golden.dig("chart", "planets", "Moon", "longitude"), Time.iso8601(golden.dig("meta", "utc"))).as_json.fetch("periods")

      assert_equal old.map { it.values_at("lord", "years") }, new.map { it.values_at("lord", "years") }
      assert_equal old.first.fetch("start"), new.first.fetch("start")
    end
  end

  # Worked by hand. Moon at 44°: Rohini runs from 40° to 53°20', lord Moon, 10 years. The Moon has
  # crossed 4° of 13°20', 0.3 of it, so 3 years of the Moon period were gone at birth and 7 are left.
  # 7 years of 365.25 days after 2000-01-01 12:00 UT is 2557 days less 6 hours: 2007-01-01 06:00 UT.
  test "hand-worked: the Moon 30% into Rohini leaves 7 of the Moon's 10 years" do
    rohini = dasha(44.0)

    assert_in_delta 7.0, rohini.balance, 1e-9
    assert_equal Time.utc(2007, 1, 1, 6), rohini.mahadashas.first.ends_at
    assert_equal({ "lord" => "Moon", "start" => "2000-01-01", "end" => "2007-01-01", "years" => 10 }, rohini.as_json.dig("periods", 0))
    # 3 years before birth: 1095.75 days. 1997 to 1999 have no 29 February, so 1996-12-31 18:00 UT.
    assert_equal Time.utc(1996, 12, 31, 18), rohini.cycle_start
    assert_equal Time.utc(2014, 1, 1), rohini.mahadashas.second.ends_at # then Mars, 7 years
  end

  # Moon at 359°: Revati runs from 346°40' to 360°, lord Mercury, 17 years. Crossed: 12°20' of 13°20',
  # 0.925, so 1.275 years are left: 465.69375 days, which after 2000-01-01 12:00 UT is 2001-04-11 04:39 UT.
  test "hand-worked: the Moon near the end of Revati leaves little of Mercury's 17 years" do
    revati = dasha(359.0)

    assert_equal "Mercury", revati.mahadashas.first.lord
    assert_in_delta 1.275, revati.balance, 1e-9
    assert_equal "2001-04-11", revati.as_json.dig("periods", 0, "end")
    assert_equal "Ketu", revati.mahadashas.second.lord
  end

  test "a Moon that has just entered its nakshatra gives the whole first period" do
    ashwini = dasha(0.0)

    assert_equal 7.0, ashwini.balance
    assert_equal BIRTH, ashwini.cycle_start
    assert_equal BIRTH + (7 * Astro::Vimshottari::YEAR), ashwini.mahadashas.first.ends_at
  end

  test "the periods start with the lord of the Moon's nakshatra and follow the Vimshottari order" do
    assert_equal %w[Moon Mars Rahu Jupiter Saturn Mercury Ketu Venus Sun], dasha(44.0).mahadashas.map(&:lord)
  end

  test "the periods follow each other and the cycle ends 120 years after it began" do
    cycle = dasha(100.0, Time.utc(1985, 11, 23, 22, 41))
    periods = cycle.mahadashas

    assert_equal cycle.birth, periods.first.starts_at
    periods.each_cons(2) { |previous, period| assert_equal previous.ends_at, period.starts_at }
    periods.drop(1).each { |period| assert_equal period.years * Astro::Vimshottari::YEAR, period.ends_at - period.starts_at }
    assert_equal cycle.cycle_start + (120 * Astro::Vimshottari::YEAR), periods.last.ends_at
    assert_in_delta cycle.balance * Astro::Vimshottari::YEAR, periods.first.ends_at - periods.first.starts_at, 1e-6
  end

  test "dates are UTC calendar dates" do
    period = dasha(0.0, Time.new(2000, 1, 1, 3, 0, 0, "+05:30")).mahadashas.first

    assert_equal "1999-12-31", period.as_json.fetch("start")
  end

  test "the stored shape adds the balance at birth" do
    assert_equal %w[system balance_years periods], dasha(44.0).as_json.keys
  end
end
