module Astro
  # A birth as people give it: the date and the clock time where it happened, in an IANA time zone. It
  # works out the UTC instant and the Julian Day the ephemeris needs. (The old code took the clock time
  # for UTC, which put the Ascendant and the Moon in the wrong place for most people.)
  #
  # The zone's rules on that date apply, including summer time and old offsets: Kolkata used local mean
  # time (+5:53:28) before 1854 and +6:30 in the war years. That history comes from the system's tzdata
  # (Debian builds it with backzone); see the note on tzinfo-data in the Gemfile. Dates are proleptic
  # Gregorian, as in the old code and in Swiss Ephemeris' Gregorian calendar flag.
  class BirthMoment
    class Invalid < ArgumentError; end

    CLOCK = /\A(\d{1,2}):(\d{2})(?::(\d{2}))?\z/

    attr_reader :year, :month, :day, :hour, :minute, :second, :time_zone, :utc

    # date: a Date, or anything with year, month and day. time: "HH:MM", "HH:MM:SS", or anything with
    # hour, min and sec, such as the Time a time column gives. time_zone: an IANA identifier such as
    # "Asia/Kolkata". dst: only for a clock time that happened twice because the clocks went back: true
    # for the first time (still summer time), false for the second. Without it such a time is refused.
    def initialize(date:, time:, time_zone:, dst: nil)
      @year, @month, @day = calendar_date(date)
      @hour, @minute, @second = clock_time(time)
      @time_zone = time_zone.to_s
      @utc = to_utc(find_zone, dst)
      freeze
    end

    # Seconds the local clock was ahead of UTC at the birth.
    def utc_offset
      (local_time - utc).to_i
    end

    # The Julian Day (UT) of a Time, with the hour arithmetic of the old code, so the golden fixtures' JDs
    # match exactly. Fractions of a second are dropped.
    def self.julian_day(time)
      utc = time.getutc
      SwissEphemeris.julday(utc.year, utc.month, utc.day, utc.hour + (utc.min / 60.0) + (utc.sec / 3600.0))
    end

    def julian_day
      self.class.julian_day(utc)
    end

    private
      def calendar_date(date)
        unless date.respond_to?(:year) && date.respond_to?(:month) && date.respond_to?(:day)
          raise Invalid, "the birth date must be a date, got #{date.inspect}"
        end

        parts = [ date.year, date.month, date.day ]
        return parts if Date.valid_date?(*parts, Date::GREGORIAN)

        raise Invalid, "there is no such date as #{parts.join("-")}"
      end

      def clock_time(time)
        parts =
          if time.is_a?(String)
            time.match(CLOCK)&.captures&.map(&:to_i) # a missing second becomes 0
          elsif time.respond_to?(:hour) && time.respond_to?(:min) && time.respond_to?(:sec)
            [ time.hour, time.min, time.sec ]
          end
        hour, minute, second = parts
        return parts if parts && (0..23).cover?(hour) && (0..59).cover?(minute) && (0..59).cover?(second)

        raise Invalid, "the birth time must be a clock time such as 14:30 or 14:30:15, got #{time.inspect}"
      end

      def find_zone
        TZInfo::Timezone.get(time_zone)
      rescue TZInfo::InvalidTimezoneIdentifier
        raise Invalid, "unknown time zone #{time_zone.inspect}"
      end

      def local_time
        Time.utc(year, month, day, hour, minute, second)
      end

      def to_utc(zone, dst)
        zone.local_to_utc(local_time, dst).utc
      rescue TZInfo::PeriodNotFound
        raise Invalid, "#{described} did not happen in #{time_zone}: the clocks skipped it when summer time " \
          "began. Check the time and the time zone."
      rescue TZInfo::AmbiguousTime
        raise Invalid, "#{described} happened twice in #{time_zone}, because the clocks went back. Say whether " \
          "the birth was the first time (summer time) or the second."
      end

      def described
        format("%04d-%02d-%02d %02d:%02d", year, month, day, hour, minute)
      end
  end
end
