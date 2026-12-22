module Astro
  # Vimshottari dasha: the nine planetary periods of a 120-year cycle. Ported from
  # calculate_vimshottari_dasha in vedic_calculator.py on main, with its bug fixed: the old code ran the
  # first period for its full length from birth.
  #
  # The cycle starts when the Moon enters a nakshatra, with that nakshatra's lord. At birth the Moon has
  # already crossed part of its nakshatra, and the same share of the first period has gone by before
  # birth. What is left of it, the balance, is the first period of life; the other eight follow in full.
  class Vimshottari
    # The old code's year: 365.25 days. Kept for the as-is port and for the balance fix alike (plan §5),
    # so all dates stay on one convention. 365.25 days are exactly 31,557,600 seconds.
    YEAR = 31_557_600

    # One mahadasha. starts_at and ends_at are UTC Times (the first starts at birth); years is the lord's
    # full period from Constants::DASHA_YEARS, also for the first, which lasts only the balance.
    Period = Data.define(:lord, :starts_at, :ends_at, :years) do
      # The old code's shape: start and end as UTC calendar dates.
      def as_json(*)
        { "lord" => lord, "start" => starts_at.strftime("%Y-%m-%d"), "end" => ends_at.strftime("%Y-%m-%d"), "years" => years }
      end
    end

    # cycle_start: when the first period began, before birth unless the Moon had just entered its
    # nakshatra; antardashas (M4-05) count from it. balance: years of the first period left at birth.
    attr_reader :birth, :moon_longitude, :cycle_start, :balance, :mahadashas

    # birth: the birth instant (any Time; it is taken in UTC). moon_longitude: the Moon's sidereal longitude.
    def initialize(birth:, moon_longitude:)
      @birth = birth.getutc
      @moon_longitude = moon_longitude
      first_lord = Nakshatra.at(moon_longitude).lord
      # Whole seconds: the Moon's position is not known to a second of dasha anyway.
      elapsed = (fraction_crossed * Constants::DASHA_YEARS.fetch(first_lord) * YEAR).round
      @cycle_start = @birth - elapsed
      @balance = ((Constants::DASHA_YEARS.fetch(first_lord) * YEAR) - elapsed) / YEAR.to_f
      @mahadashas = periods(first_lord).freeze
      freeze
    end

    # The old code's shape without current_mahadasha, which is never stored (plan §6; M4-05 works it out),
    # plus balance_years, new.
    def as_json(*)
      { "system" => "Vimshottari", "balance_years" => balance, "periods" => mahadashas.map(&:as_json) }
    end

    private
      # The share of its nakshatra the Moon had crossed at birth, from 0 up to 1.
      def fraction_crossed
        (Zodiac.normalize(moon_longitude) % Constants::NAKSHATRA_SPAN) / Constants::NAKSHATRA_SPAN
      end

      def periods(first_lord)
        first = Constants::NAKSHATRA_LORDS.index(first_lord)
        elapsed_years = 0
        Array.new(9) do |i|
          lord = Constants::NAKSHATRA_LORDS[(first + i) % 9]
          years = Constants::DASHA_YEARS.fetch(lord)
          starts_at = i.zero? ? birth : cycle_start + (elapsed_years * YEAR)
          elapsed_years += years
          Period.new(lord:, starts_at:, ends_at: cycle_start + (elapsed_years * YEAR), years:)
        end
      end
  end
end
