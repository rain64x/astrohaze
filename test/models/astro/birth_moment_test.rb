require "test_helper"

class Astro::BirthMomentTest < ActiveSupport::TestCase
  def moment(date, time, time_zone, **options)
    Astro::BirthMoment.new(date: Date.parse(date), time:, time_zone:, **options)
  end

  test "turns a local clock time into UTC with the zone's offset on that date" do
    birth = moment("1990-05-15", "10:30", "Asia/Kolkata")

    assert_equal Time.utc(1990, 5, 15, 5, 0), birth.utc
    assert_equal 19_800, birth.utc_offset
  end

  test "summer time is applied" do
    assert_equal Time.utc(2021, 7, 4, 16), moment("2021-07-04", "12:00", "America/New_York").utc
    assert_equal Time.utc(2021, 1, 4, 17), moment("2021-01-04", "12:00", "America/New_York").utc
  end

  test "uses the offsets a zone had in the past" do
    assert_equal 21_208, moment("1850-01-01", "12:00", "Asia/Kolkata").utc_offset # local mean time, +5:53:28
    assert_equal 23_400, moment("1943-01-01", "12:00", "Asia/Kolkata").utc_offset # war time, +6:30
    assert_equal Time.utc(1970, 1, 1, 11), moment("1970-01-01", "12:00", "Europe/London").utc # British Standard Time
  end

  test "keeps the history of zones tzdata has merged since 1970" do
    message = "this tzdata has no history before 1970 for merged zones (the tzinfo-data gem is built that " \
      "way): births in Iceland, the Netherlands, Norway and more would get the wrong offset"
    assert_equal 1172, moment("1930-01-15", "12:00", "Europe/Amsterdam").utc_offset, message # +0:19:32
    assert_equal(-3600, moment("1950-01-15", "12:00", "Atlantic/Reykjavik").utc_offset, message)
  end

  test "the Julian Day is computed the way the old code and the golden fixtures compute it" do
    golden = JSON.parse(File.read(Rails.root.join("test/fixtures/golden/kolkata_1919.json"))).fetch("meta")
    utc = Time.iso8601(golden.fetch("utc"))
    birth = Astro::BirthMoment.new(date: utc.to_date, time: utc, time_zone: "Etc/UTC")

    assert_equal golden.fetch("jd"), birth.julian_day
  end

  test "takes the time as a string with or without seconds, or as a Time from a time column" do
    assert_equal Time.utc(2001, 2, 2, 9, 5, 30), moment("2001-02-02", "09:05:30", "UTC").utc
    assert_equal Time.utc(2001, 2, 2, 9, 5), moment("2001-02-02", "9:05", "UTC").utc
    assert_equal Time.utc(2001, 2, 2, 9, 5, 30), moment("2001-02-02", Time.utc(2000, 1, 1, 9, 5, 30), "UTC").utc
  end

  test "dates are proleptic Gregorian, as in the old code" do
    birth = Astro::BirthMoment.new(date: Date.new(1500, 3, 10, Date::GREGORIAN), time: "12:00", time_zone: "Etc/UTC")

    assert_equal SwissEphemeris.julday(1500, 3, 10, 12), birth.julian_day
  end

  test "a clock time skipped when summer time began is refused" do
    error = assert_raises(Astro::BirthMoment::Invalid) { moment("2021-03-14", "02:30", "America/New_York") }
    assert_match(/did not happen in America\/New_York/, error.message)
  end

  test "a clock time that happened twice needs to be told which one" do
    error = assert_raises(Astro::BirthMoment::Invalid) { moment("2021-11-07", "01:30", "America/New_York") }
    assert_match(/happened twice in America\/New_York/, error.message)

    assert_equal Time.utc(2021, 11, 7, 5, 30), moment("2021-11-07", "01:30", "America/New_York", dst: true).utc
    assert_equal Time.utc(2021, 11, 7, 6, 30), moment("2021-11-07", "01:30", "America/New_York", dst: false).utc
  end

  test "refuses unknown time zones, impossible times and things that are not dates" do
    assert_raises(Astro::BirthMoment::Invalid) { moment("2000-01-01", "12:00", "Mars/Olympus_Mons") }
    assert_raises(Astro::BirthMoment::Invalid) { moment("2000-01-01", "12:00", nil) }
    [ "24:00", "12:60", "12:00:60", "noon", "", nil, 12 ].each do |time|
      assert_raises(Astro::BirthMoment::Invalid, time.inspect) { moment("2000-01-01", time, "UTC") }
    end
    assert_raises(Astro::BirthMoment::Invalid) do
      Astro::BirthMoment.new(date: "2000-01-01", time: "12:00", time_zone: "UTC")
    end
  end

  test "is a frozen value" do
    assert_predicate moment("2000-01-01", "12:00", "UTC"), :frozen?
  end
end
