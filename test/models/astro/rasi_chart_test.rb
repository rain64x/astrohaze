require "test_helper"

class Astro::RasiChartTest < ActiveSupport::TestCase
  def chart_at(time, latitude = 28.6139, longitude = 77.2090) # New Delhi
    julian_day = Astro::BirthMoment.new(date: time.to_date, time:, time_zone: "Etc/UTC").julian_day
    Astro::RasiChart.new(julian_day:, latitude:, longitude:)
  end

  test "retrograde comes from each planet's speed" do
    april = chart_at(Time.utc(2023, 4, 25, 12)) # Mercury retrograde from 21 April to 14 May 2023
    june = chart_at(Time.utc(2023, 6, 1, 12))
    july = chart_at(Time.utc(2023, 7, 1, 12)) # Saturn retrograde from 17 June to 4 November 2023

    assert april.planets.fetch("Mercury").retrograde?
    assert_not june.planets.fetch("Mercury").retrograde?
    assert july.planets.fetch("Saturn").retrograde?
    assert_not june.planets.fetch("Saturn").retrograde?
  end

  test "the Sun and Moon are never retrograde, the mean nodes always" do
    [ Time.utc(1919, 5, 28, 14), Time.utc(1985, 11, 23, 22), Time.utc(2027, 6, 11, 6) ].each do |time|
      chart = chart_at(time)
      assert_not chart.planets.fetch("Sun").retrograde?
      assert_not chart.planets.fetch("Moon").retrograde?
      assert chart.planets.fetch("Rahu").retrograde?
      assert chart.planets.fetch("Ketu").retrograde?
    end
  end

  test "Ketu is opposite Rahu and the ascendant opens the first house" do
    chart = chart_at(Time.utc(2001, 2, 2, 9, 5))
    rahu, ketu = chart.planets.values_at("Rahu", "Ketu")

    assert_in_delta 180, (ketu.longitude - rahu.longitude) % 360, 1e-9
    assert_equal 1, chart.ascendant.house
    assert_equal chart.ascendant.sign, chart.houses.first.sign
    assert_equal 12, chart.houses.map(&:sign).uniq.size
  end

  test "the ascendant has no retrograde flag in the stored shape" do
    json = chart_at(Time.utc(2001, 2, 2, 9, 5)).as_json.fetch("planets")

    assert_not json.fetch("Ascendant").key?("retrograde")
    assert_equal false, json.fetch("Sun").fetch("retrograde")
  end

  test "a birth inside the polar circle still gets an ascendant and twelve houses" do
    chart = chart_at(Time.utc(1990, 1, 15, 3), 69.6492, 18.9553) # Tromsø; the old code raised here

    assert_equal 12, chart.houses.size
    assert_includes Astro::Constants::SIGNS, chart.ascendant.sign
    assert_equal chart.ascendant.sign, chart.houses.first.sign
  end
end
