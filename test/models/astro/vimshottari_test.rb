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
    assert_equal({ "lord" => "Moon", "start" => "2000-01-01", "end" => "2007-01-01", "years" => 10 },
      rohini.as_json.dig("periods", 0).except("antardashas"))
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

  # Ketu's 7 years: Ketu/Ketu lasts 7 × 7/120 years (149.14 days, the textbook 4 months 27 days), Ketu/Venus
  # 7 × 20/120 (1 year 2 months), Ketu/Sun 7 × 6/120 (4 months 6 days). 1/120 of a year is 262,980 s.
  test "hand-worked: the antardashas of a whole Ketu period" do
    ketu = dasha(0.0).mahadashas.first

    assert_equal %w[Ketu Venus Sun Moon Mars Rahu Jupiter Saturn Mercury], ketu.antardashas.map(&:lord)
    assert_equal [ 7 * 7, 7 * 20, 7 * 6 ].map { it * 262_980 }, ketu.antardashas.first(3).map { it.ends_at - it.starts_at }
  end

  # Moon at 44°: 3 of the Moon's 10 years had gone by at birth. Its antardashas Moon (10/12 year), Mars
  # (7/12) and Rahu (1.5) fill 2.917 years, so they were over. Jupiter (16/12) runs from 2.917 to 4.25 years
  # after the cycle began at 1996-12-31 18:00 UT: it is running at birth, and ends 1552.3125 days after
  # the cycle began, at 2001-04-02 01:30 UT.
  test "hand-worked: the first mahadasha keeps only the antardashas from birth on" do
    moon = dasha(44.0).mahadashas.first

    assert_equal %w[Jupiter Saturn Mercury Ketu Venus Sun], moon.antardashas.map(&:lord)
    assert_equal BIRTH, moon.antardashas.first.starts_at
    assert_equal Time.utc(2001, 4, 2, 1, 30), moon.antardashas.first.ends_at
  end

  test "each mahadasha's antardashas follow each other and fill it" do
    periods = dasha(100.0).mahadashas

    periods.each do |period|
      assert_equal period.starts_at, period.antardashas.first.starts_at, period.lord
      assert_equal period.ends_at, period.antardashas.last.ends_at, period.lord
      period.antardashas.each_cons(2) { |previous, sub| assert_equal previous.ends_at, sub.starts_at }
    end
    assert periods.drop(1).all? { it.antardashas.size == 9 }
  end

  # Rohini births: Moon until 2007-01-01 06:00 UT, then Mars. Mars/Mars lasts 149.14 days (to 30 May 2007),
  # then Mars/Rahu 1.05 years.
  test "the current period is worked out for the time asked about" do
    rohini = dasha(44.0)
    lords = ->(time) { rohini.current(time).then { [ it.mahadasha.lord, it.antardasha.lord ] } }

    assert_equal %w[Moon Jupiter], lords.(Time.utc(2000, 6, 1))
    assert_equal %w[Mars Mars], lords.(Time.utc(2007, 1, 1, 6)) # the moment Mars begins
    assert_equal %w[Mars Rahu], lords.(Time.utc(2008, 1, 1))
    assert_equal lords.(Time.utc(2000, 6, 1)), lords.(Time.new(2000, 6, 1, 5, 30, 0, "+05:30"))
    assert_nil rohini.current(BIRTH - 1)
    assert_nil rohini.current(rohini.cycle_start + (120 * Astro::Vimshottari::YEAR))
  end

  test "the current period defaults to now and is not part of the stored shape" do
    newborn = dasha(44.0, Time.now - 3600)

    assert_equal %w[Moon Jupiter], [ newborn.current.mahadasha.lord, newborn.current.antardasha.lord ]
    assert_not newborn.as_json.to_s.include?("current")
  end

  test "dates are UTC calendar dates" do
    period = dasha(0.0, Time.new(2000, 1, 1, 3, 0, 0, "+05:30")).mahadashas.first

    assert_equal "1999-12-31", period.as_json.fetch("start")
  end

  test "the stored shape adds the balance at birth" do
    assert_equal %w[system balance_years periods], dasha(44.0).as_json.keys
  end
end
