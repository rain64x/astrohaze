require "monitor"

# Ruby bindings for the vendored Swiss Ephemeris (vendor/swisseph), loaded through FFI.
#
# The C library keeps state between calls: the ephemeris path, the sidereal mode and its open data
# files. By default it keeps one copy per native thread, and the path is set once per process (see
# prepare), so threads other than the first would not see it. libswe is therefore built with -DTLSOFF
# (see lib/tasks/swisseph.rake): one copy for the whole process, and every method here runs inside one
# lock. Calls that depend on the sidereal mode set it themselves inside that lock, so no caller relies
# on state another thread may have changed.
module SwissEphemeris
  ROOT = File.expand_path("..", __dir__)
  BUILD_PATH = File.join(ROOT, "tmp/swisseph/libswe.so")
  # Swiss Ephemeris' own SE_EPHE_PATH environment variable, when set, takes precedence over this.
  EPHE_PATH = File.join(ROOT, "vendor/ephe")
  # The Julian Days (UT) the data files in vendor/ephe cover, one day inside their edges: 1800-01-02 to
  # 2399-12-31. Outside them Swiss Ephemeris falls back to its built-in Moshier ephemeris; inside them
  # that fallback means the files were not found, and calc_ut raises DataFilesNotFound.
  EPHE_RANGE = 2378497.5..2597640.5

  SUN = 0
  MOON = 1
  MERCURY = 2
  VENUS = 3
  MARS = 4
  JUPITER = 5
  SATURN = 6
  MEAN_NODE = 10
  TRUE_NODE = 11

  SEFLG_SWIEPH = 2
  SEFLG_MOSEPH = 4
  SEFLG_SPEED = 256
  SEFLG_SIDEREAL = 64 * 1024
  GREGORIAN = 1

  SIDEREAL_MODES = { lahiri: 1 }.freeze

  class Error < StandardError; end
  class LibraryNotFound < Error; end
  class DataFilesNotFound < Error; end

  # One body's position. Longitudes and latitudes are in degrees, distance in AU, speeds per day.
  Position = Data.define(:longitude, :latitude, :distance, :longitude_speed, :latitude_speed, :distance_speed, :flags) do
    def retrograde? = longitude_speed.negative?

    # True when the date lies outside the data files' years (EPHE_RANGE) and Swiss Ephemeris fell back
    # to its less precise built-in Moshier ephemeris.
    def moshier? = flags.anybits?(SEFLG_MOSEPH)
  end

  # cusps: houses 1 to 12. porphyry_fallback: the house system cannot be drawn at this latitude
  # (Placidus and Koch fail inside the polar circles), so the cusps are Porphyry's; the ascendant and
  # MC are still right.
  Houses = Data.define(:ascendant, :mc, :cusps, :porphyry_fallback)

  LOCK = Monitor.new
  private_constant :LOCK

  class << self
    # The shared library to load: SWISSEPH_LIB, else the one `bin/rails swisseph:build` writes.
    def library_path(env = ENV, build_path: BUILD_PATH)
      path = env["SWISSEPH_LIB"].to_s
      if path.empty?
        return build_path if File.exist?(build_path)

        raise LibraryNotFound, "Swiss Ephemeris library not found at #{build_path}. Build it with " \
          "`bin/rails swisseph:build`, or set SWISSEPH_LIB to a libswe.so built from vendor/swisseph. " \
          "In the dev container, rebuild the image: docker compose -f compose.dev.yml build web"
      end
      return path if File.exist?(path)

      raise LibraryNotFound, "SWISSEPH_LIB is #{path}, but there is no file there. Build one with " \
        "`bin/rails swisseph:build SWISSEPH_OUT=#{path}`."
    end

    # Runs the block holding the library's lock, with the ephemeris files ready. Nested calls are fine.
    def synchronize
      LOCK.synchronize do
        prepare
        yield
      end
    end

    def version
      synchronize { Native.swe_version(FFI::MemoryPointer.new(:char, 256)) }
    end

    # Julian Day (UT) of a Gregorian date; hour is the decimal hour in UT.
    def julday(year, month, day, hour)
      { year:, month:, day: }.each do |name, value|
        raise ArgumentError, "#{name} must be an Integer, got #{value.inspect}" unless value.is_a?(Integer)
      end
      hour = number(hour, "hour")

      synchronize { Native.swe_julday(year, month, day, hour, GREGORIAN) }
    end

    # Position of a body at a Julian Day (UT). Tropical unless sidereal: names a SIDEREAL_MODES key.
    def calc_ut(jd, body, sidereal: nil)
      jd = number(jd, "jd")

      synchronize do
        flags = SEFLG_SWIEPH | SEFLG_SPEED
        flags |= apply_sidereal_mode(sidereal) if sidereal
        xx = FFI::MemoryPointer.new(:double, 6)
        serr = FFI::MemoryPointer.new(:char, 256)
        result = Native.swe_calc_ut(jd, body, flags, xx, serr)
        if result.negative?
          message = serr.read_string
          raise Error, message.empty? ? "swe_calc_ut failed for body #{body} at JD #{jd}" : message
        end
        if result.anybits?(SEFLG_MOSEPH) && EPHE_RANGE.cover?(jd)
          raise DataFilesNotFound, "#{serr.read_string.split.join(" ")} The data files cover JD #{jd}, so they are missing " \
            "or the path is wrong: check #{EPHE_PATH} and the SE_EPHE_PATH environment variable."
        end

        longitude, latitude, distance, longitude_speed, latitude_speed, distance_speed = xx.read_array_of_double(6)
        Position.new(longitude:, latitude:, distance:, longitude_speed:, latitude_speed:, distance_speed:, flags: result)
      end
    end

    # Ascendant, MC and house cusps for a Julian Day (UT) and a place (degrees, north and east
    # positive). system: Swiss Ephemeris' one-letter house system code, Placidus by default.
    def houses(jd, latitude, longitude, system: "P", sidereal: nil)
      jd = number(jd, "jd")
      latitude = number(latitude, "latitude", -90..90)
      longitude = number(longitude, "longitude", -180..180)
      system = system.to_s
      raise ArgumentError, "house system must be one ASCII letter, got #{system.inspect}" unless system.match?(/\A[A-Za-z]\z/)

      synchronize do
        flags = sidereal ? apply_sidereal_mode(sidereal) : 0
        cusps = FFI::MemoryPointer.new(:double, 37)
        ascmc = FFI::MemoryPointer.new(:double, 10)
        result = Native.swe_houses_ex(jd, flags, latitude, longitude, system.ord, cusps, ascmc)
        ascendant, mc = ascmc.read_array_of_double(2)
        Houses.new(ascendant:, mc:, cusps: cusps.read_array_of_double(13).drop(1), porphyry_fallback: result.negative?)
      end
    end

    # The ayanamsa (degrees between the tropical and the sidereal zodiac) at a Julian Day (UT),
    # without nutation. mode names a SIDEREAL_MODES key.
    def ayanamsa_ut(jd, mode: :lahiri)
      jd = number(jd, "jd")

      synchronize do
        apply_sidereal_mode(mode)
        Native.swe_get_ayanamsa_ut(jd)
      end
    end

    private
      # Points the library at the ephemeris files once per process. A forked child (parallel test
      # workers, a clustered web server) inherits its parent's open data files and would share their
      # read positions with it, so it closes them and opens its own.
      def prepare
        return if @prepared_pid == Process.pid

        Native.swe_close if @prepared_pid
        Native.swe_set_ephe_path(EPHE_PATH)
        @prepared_pid = Process.pid
      end

      # The value as a Float, when it is a finite number (within range, if one is given). Nothing else
      # may reach the C library, which trusts its inputs: in Ruby, nil.to_f is 0.0 and "1e400".to_f is
      # Infinity, and both would give a chart for a place or a time nobody asked for.
      def number(value, name, range = nil)
        float = Float(value) if value.is_a?(Numeric)
        return float if float&.finite? && (range.nil? || range.cover?(float))

        raise ArgumentError, "#{name} must be a finite number#{" within #{range}" if range}, got #{value.inspect}"
      end

      # Sets the sidereal mode a SIDEREAL_MODES key names and returns the flag that asks for it. nil is
      # an error like any unknown name: it must never mean "whatever mode the last caller set".
      def apply_sidereal_mode(name)
        mode = SIDEREAL_MODES.fetch(name) { raise ArgumentError, "unknown sidereal mode #{name.inspect}" }
        Native.swe_set_sid_mode(mode, 0.0, 0.0)
        SEFLG_SIDEREAL
      end
  end
end
