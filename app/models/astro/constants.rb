module Astro
  # The fixed tables of Vedic astrology the calculations use, ported unchanged from the old Python code
  # (branch main: python/vedic_calculator.py and python/yoga_detector.py). Names are strings, as in the
  # stored chart JSON.
  module Constants
    SIGNS = %w[
      Aries Taurus Gemini Cancer Leo Virgo
      Libra Scorpio Sagittarius Capricorn Aquarius Pisces
    ].freeze

    NAKSHATRAS = [
      "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra",
      "Punarvasu", "Pushya", "Ashlesha", "Magha", "Purva Phalguni", "Uttara Phalguni",
      "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyeshtha",
      "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Shatabhisha",
      "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
    ].freeze

    # Lord of each nakshatra, repeating every nine; also the order of the Vimshottari periods.
    NAKSHATRA_LORDS = %w[Ketu Venus Sun Moon Mars Rahu Jupiter Saturn Mercury].freeze

    # The nine grahas, in the order the old code lists them in a chart.
    GRAHAS = %w[Sun Moon Mars Mercury Jupiter Venus Saturn Rahu Ketu].freeze

    NAKSHATRA_SPAN = 360.0 / 27 # 13°20'
    PADA_SPAN = NAKSHATRA_SPAN / 4 # 3°20'

    # Length of each lord's Vimshottari period, in years. They add up to 120.
    DASHA_YEARS = {
      "Ketu" => 7, "Venus" => 20, "Sun" => 6, "Moon" => 10, "Mars" => 7,
      "Rahu" => 18, "Jupiter" => 16, "Saturn" => 19, "Mercury" => 17
    }.freeze

    EXALTATION = {
      "Sun" => "Aries", "Moon" => "Taurus", "Mars" => "Capricorn",
      "Mercury" => "Virgo", "Jupiter" => "Cancer", "Venus" => "Pisces",
      "Saturn" => "Libra", "Rahu" => "Taurus", "Ketu" => "Scorpio"
    }.freeze

    # The sign opposite each exaltation.
    DEBILITATION = {
      "Sun" => "Libra", "Moon" => "Scorpio", "Mars" => "Cancer",
      "Mercury" => "Pisces", "Jupiter" => "Capricorn", "Venus" => "Virgo",
      "Saturn" => "Aries", "Rahu" => "Scorpio", "Ketu" => "Taurus"
    }.freeze

    # The signs each planet rules. Rahu and Ketu rule none.
    OWN_SIGNS = {
      "Sun" => [ "Leo" ], "Moon" => [ "Cancer" ],
      "Mars" => %w[Aries Scorpio], "Mercury" => %w[Gemini Virgo],
      "Jupiter" => %w[Sagittarius Pisces], "Venus" => %w[Taurus Libra],
      "Saturn" => %w[Capricorn Aquarius],
      "Rahu" => [], "Ketu" => []
    }.transform_values(&:freeze).freeze

    # The lord of each sign, in sign order: OWN_SIGNS turned around, as the old get_house_lord did.
    SIGN_LORDS = SIGNS.to_h { |sign| [ sign, OWN_SIGNS.find { |_, signs| signs.include?(sign) }.first ] }.freeze
  end
end
