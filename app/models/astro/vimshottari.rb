module Astro
  # Vimshottari dasha: the nine planetary periods of a 120-year cycle. Ported from
  # calculate_vimshottari_dasha in vedic_calculator.py on main, with its bug fixed: the old code ran the
  # first period for its full length from birth.
  #
  # The cycle starts when the Moon enters a nakshatra, with that nakshatra's lord. At birth the Moon has
  # already crossed part of its nakshatra, and the same share of the first period has gone by before
  # birth. What is left of it, the balance, is the first period of life; the other eight follow in full.
  #
  # Each mahadasha divides into nine antardashas, in the same order starting with its own lord, each
  # lasting the mahadasha's years times the sub-lord's years over 120. Those of the first mahadasha
  # count from the cycle's start, so the ones over before birth are left out and the one running at
  # birth starts at birth. Which period is running is worked out for a given time (#current), never stored.
  class Vimshottari
    # The old code's year: 365.25 days. Kept for the as-is port and for the balance fix alike (plan §5),
    # so all dates stay on one convention. 365.25 days are exactly 31,557,600 seconds.
    YEAR = 31_557_600

    # One antardasha: its lord and when it runs (UTC Times).
    SubPeriod = Data.define(:lord, :starts_at, :ends_at) do
      def covers?(time) = starts_at <= time && time < ends_at

      def as_json(*)
        { "lord" => lord, "start" => starts_at.strftime("%Y-%m-%d"), "end" => ends_at.strftime("%Y-%m-%d") }
      end
    end

    # One mahadasha. starts_at and ends_at are UTC Times (the first starts at birth); years is the lord's
    # full period from Constants::DASHA_YEARS, also for the first, which lasts only the balance.
    # antardashas: its SubPeriods from birth on.
    Period = Data.define(:lord, :starts_at, :ends_at, :years, :antardashas) do
      def covers?(time) = starts_at <= time && time < ends_at

      # The old code's shape (start and end as UTC calendar dates), plus antardashas, new.
      def as_json(*)
        {
          "lord" => lord, "start" => starts_at.strftime("%Y-%m-%d"), "end" => ends_at.strftime("%Y-%m-%d"),
          "years" => years, "antardashas" => antardashas.map(&:as_json)
        }
      end
    end

    # The periods running at a given time.
    Current = Data.define(:mahadasha, :antardasha)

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

    # The mahadasha and antardasha running at a time (default now), or nil before birth and after the
    # cycle's 120 years. Never stored: a stored current period goes stale (plan §1).
    def current(at = Time.now)
      at = at.getutc
      mahadasha = mahadashas.find { |period| period.covers?(at) } or return
      Current.new(mahadasha:, antardasha: mahadasha.antardashas.find { |period| period.covers?(at) })
    end

    # The old code's shape without current_mahadasha, which is never stored (plan §6), plus
    # balance_years, new.
    def as_json(*)
      { "system" => "Vimshottari", "balance_years" => balance, "periods" => mahadashas.map(&:as_json) }
    end

    private
      # The share of its nakshatra the Moon had crossed at birth, from 0 up to 1.
      def fraction_crossed
        (Zodiac.normalize(moon_longitude) % Constants::NAKSHATRA_SPAN) / Constants::NAKSHATRA_SPAN
      end

      def periods(first_lord)
        elapsed_years = 0
        in_order_from(first_lord).map do |lord|
          years = Constants::DASHA_YEARS.fetch(lord)
          full_start = cycle_start + (elapsed_years * YEAR)
          elapsed_years += years
          Period.new(lord:, starts_at: [ full_start, birth ].max, ends_at: cycle_start + (elapsed_years * YEAR), years:,
            antardashas: antardashas(lord, years, full_start).freeze)
        end
      end

      # A mahadasha's SubPeriods from its full start, without those over before birth. Lengths in whole
      # seconds: years * sub-lord's years / 120 years of 31,557,600 s is years * sub-years * 262,980 s.
      def antardashas(lord, years, full_start)
        offset = 0
        in_order_from(lord).filter_map do |sub_lord|
          starts_at = full_start + offset
          offset += years * Constants::DASHA_YEARS.fetch(sub_lord) * (YEAR / 120)
          ends_at = full_start + offset
          SubPeriod.new(lord: sub_lord, starts_at: [ starts_at, birth ].max, ends_at:) if ends_at > birth
        end
      end

      # The nine lords in Vimshottari order, starting with the given one.
      def in_order_from(lord)
        Constants::NAKSHATRA_LORDS.rotate(Constants::NAKSHATRA_LORDS.index(lord))
      end
  end
end
