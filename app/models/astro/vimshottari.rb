module Astro
  # Vimshottari dasha: the nine planetary periods of a 120-year cycle, starting at birth with the lord of
  # the Moon's nakshatra. Ported from calculate_vimshottari_dasha in vedic_calculator.py on main.
  #
  # Still ported as-is, bug included: the first period runs its full length from birth, while it should
  # only run for the part of the Moon's nakshatra still ahead (M4-04 fixes that).
  class Vimshottari
    # The old code's year: 365.25 days. Kept for the as-is port and for the balance fix alike (plan §5),
    # so all dates stay on one convention. 365.25 days are exactly 31,557,600 seconds.
    YEAR = 31_557_600

    # One mahadasha. starts_at and ends_at are UTC Times; years is the lord's period from
    # Constants::DASHA_YEARS.
    Period = Data.define(:lord, :starts_at, :ends_at, :years) do
      # The old code's shape: start and end as UTC calendar dates.
      def as_json(*)
        { "lord" => lord, "start" => starts_at.strftime("%Y-%m-%d"), "end" => ends_at.strftime("%Y-%m-%d"), "years" => years }
      end
    end

    attr_reader :birth, :moon_longitude, :mahadashas

    # birth: the birth instant (any Time; it is taken in UTC). moon_longitude: the Moon's sidereal longitude.
    def initialize(birth:, moon_longitude:)
      @birth = birth.getutc
      @moon_longitude = moon_longitude
      @mahadashas = periods.freeze
      freeze
    end

    # The old code's shape without current_mahadasha, which is never stored (plan §6; M4-05 works it out).
    def as_json(*)
      { "system" => "Vimshottari", "periods" => mahadashas.map(&:as_json) }
    end

    private
      def periods
        first = Constants::NAKSHATRA_LORDS.index(Nakshatra.at(moon_longitude).lord)
        starts_at = birth
        Array.new(9) do |i|
          lord = Constants::NAKSHATRA_LORDS[(first + i) % 9]
          years = Constants::DASHA_YEARS.fetch(lord)
          ends_at = starts_at + (years * YEAR)
          Period.new(lord:, starts_at:, ends_at:, years:).tap { starts_at = ends_at }
        end
      end
  end
end
