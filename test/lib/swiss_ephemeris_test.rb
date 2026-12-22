require "test_helper"

class SwissEphemerisTest < ActiveSupport::TestCase
  J2000 = 2451545.0 # 2000-01-01 12:00 UT
  LAHIRI_J2000 = 23.857092
  SUN_J2000 = 280.368919 # tropical, apparent

  test "loads the vendored release" do
    assert_match(/\A2\.10\./, SwissEphemeris.version)
  end

  test "julday gives the Julian Day of a Gregorian date in UT" do
    assert_equal J2000, SwissEphemeris.julday(2000, 1, 1, 12)
  end

  test "the Sun at J2000 comes from the vendored ephemeris files" do
    sun = SwissEphemeris.calc_ut(J2000, SwissEphemeris::SUN)

    assert_in_delta SUN_J2000, sun.longitude, 0.0001
    assert_in_delta 0.9833, sun.distance, 0.0001
    assert_not sun.retrograde?
    assert_not sun.moshier?, "expected the .se1 files in vendor/ephe to be found"
  end

  test "outside 1800-2400 it falls back to the Moshier ephemeris and says so" do
    assert SwissEphemeris.calc_ut(SwissEphemeris.julday(1600, 1, 1, 0), SwissEphemeris::SUN).moshier?
  end

  test "the data files cover the whole of EPHE_RANGE" do
    [ SwissEphemeris::EPHE_RANGE.begin, SwissEphemeris::EPHE_RANGE.end ].each do |jd|
      [ SwissEphemeris::SUN, SwissEphemeris::MOON, SwissEphemeris::MERCURY, SwissEphemeris::VENUS,
        SwissEphemeris::MARS, SwissEphemeris::JUPITER, SwissEphemeris::SATURN ].each do |body|
        assert_not SwissEphemeris.calc_ut(jd, body).moshier?, "body #{body} at JD #{jd}"
      end
    end
  end

  test "inside the data files' years a fallback to Moshier raises, and SE_EPHE_PATH comes first" do
    outside, error = in_forked_child do
      ENV["SE_EPHE_PATH"] = __dir__ # a real directory with no data files in it
      outside = SwissEphemeris.calc_ut(SwissEphemeris.julday(1600, 1, 1, 0), SwissEphemeris::SUN)
      begin
        SwissEphemeris.calc_ut(J2000, SwissEphemeris::SUN)
      rescue SwissEphemeris::DataFilesNotFound => e
        [ outside.moshier?, e.message ]
      end
    end

    assert outside, "outside 1800-2400 the fallback is still allowed"
    assert_match(/sepl_18\.se1.* not found in PATH '#{Regexp.escape(__dir__)}/, error)
    assert_includes error, "SE_EPHE_PATH"
  end

  test "sidereal positions use the Lahiri ayanamsa" do
    ayanamsa = SwissEphemeris.ayanamsa_ut(J2000)
    sidereal = SwissEphemeris.calc_ut(J2000, SwissEphemeris::SUN, sidereal: :lahiri)

    assert_in_delta LAHIRI_J2000, ayanamsa, 0.0001
    # The ayanamsa is given without nutation, the positions with it: they differ by under 0.005°.
    assert_in_delta SUN_J2000 - ayanamsa, sidereal.longitude, 0.005
  end

  test "retrograde bodies have a negative speed" do
    assert SwissEphemeris.calc_ut(J2000, SwissEphemeris::MEAN_NODE).retrograde?
  end

  test "houses give the ascendant, the MC and twelve cusps" do
    houses = SwissEphemeris.houses(J2000, 28.61, 77.21) # New Delhi

    assert_in_delta 100.190243, houses.ascendant, 0.0001
    assert_equal 12, houses.cusps.size
    assert_in_delta houses.ascendant, houses.cusps.first, 1e-9
    assert_not houses.porphyry_fallback
  end

  test "inside the polar circle Placidus falls back to Porphyry and the ascendant is still given" do
    houses = SwissEphemeris.houses(J2000, 69.65, 18.96) # Tromsø

    assert houses.porphyry_fallback
    assert_in_delta 299.082892, houses.ascendant, 0.0001
  end

  test "rejects unknown sidereal modes and house systems" do
    assert_raises(ArgumentError) { SwissEphemeris.calc_ut(J2000, SwissEphemeris::SUN, sidereal: :raman) }
    assert_raises(ArgumentError) { SwissEphemeris.ayanamsa_ut(J2000, mode: :raman) }
    assert_raises(ArgumentError) { SwissEphemeris.houses(J2000, 0, 0, system: "PP") }
  end

  test "the ayanamsa needs a mode and never reports the one another caller left behind" do
    SwissEphemeris.synchronize { SwissEphemeris::Native.swe_set_sid_mode(0, 0, 0) } # Fagan/Bradley

    error = assert_raises(ArgumentError) { SwissEphemeris.ayanamsa_ut(J2000, mode: nil) }
    assert_includes error.message, "unknown sidereal mode nil"
  end

  test "what is not a finite number never reaches the library" do
    [ nil, Float::NAN, Float::INFINITY, -Float::INFINITY, "2451545.0" ].each do |bad|
      assert_raises(ArgumentError) { SwissEphemeris.julday(2000, 1, 1, bad) }
      assert_raises(ArgumentError) { SwissEphemeris.calc_ut(bad, SwissEphemeris::SUN) }
      assert_raises(ArgumentError) { SwissEphemeris.ayanamsa_ut(bad) }
      assert_raises(ArgumentError) { SwissEphemeris.houses(bad, 0, 0) }
      assert_raises(ArgumentError) { SwissEphemeris.houses(J2000, bad, 0) }
      assert_raises(ArgumentError) { SwissEphemeris.houses(J2000, 0, bad) }
    end
    assert_raises(ArgumentError) { SwissEphemeris.julday(2000.5, 1, 1, 12) }
    assert_raises(ArgumentError) { SwissEphemeris.julday(2000, "1", 1, 12) }
  end

  test "houses take any latitude from pole to pole and any longitude from -180 to 180" do
    assert_raises(ArgumentError) { SwissEphemeris.houses(J2000, 90.001, 0) }
    assert_raises(ArgumentError) { SwissEphemeris.houses(J2000, 0, -180.001) }

    [ -90, 90 ].each do |latitude|
      houses = SwissEphemeris.houses(J2000, latitude, 180)
      assert houses.porphyry_fallback
      assert houses.cusps.all?(&:finite?)
    end
  end

  test "the house system may be a Symbol" do
    assert_equal SwissEphemeris.houses(J2000, 28.61, 77.21), SwissEphemeris.houses(J2000, 28.61, 77.21, system: :P)
  end

  test "errors from the library are raised with its message" do
    error = assert_raises(SwissEphemeris::Error) { SwissEphemeris.calc_ut(J2000, -5) }
    assert_includes error.message, "illegal planet number -5"
  end

  test "the library keeps one state for every thread, so it was built with TLSOFF" do
    SwissEphemeris.synchronize do
      SwissEphemeris::Native.swe_set_sid_mode(SwissEphemeris::SIDEREAL_MODES[:lahiri], 0, 0)
      Thread.new { SwissEphemeris::Native.swe_set_sid_mode(0, 0, 0) }.join # Fagan/Bradley

      assert_in_delta 24.7403, SwissEphemeris::Native.swe_get_ayanamsa_ut(J2000), 0.0001,
        "a sidereal mode set in another thread is not seen here: libswe was built without -DTLSOFF"
    end
  end

  test "a new thread finds the data files this process already opened" do
    SwissEphemeris.calc_ut(J2000, SwissEphemeris::SUN) # sets the ephemeris path, in this thread

    error = Thread.new do
      SwissEphemeris.calc_ut(J2000 + 1, SwissEphemeris::SUN)
      nil
    rescue SwissEphemeris::DataFilesNotFound => e
      e
    end.value

    assert_nil error, "a thread other than the first lost the ephemeris path: libswe was built without -DTLSOFF"
  end

  test "a sidereal position does not depend on the mode another caller left behind" do
    expected = SwissEphemeris.calc_ut(J2000, SwissEphemeris::MOON, sidereal: :lahiri).longitude
    SwissEphemeris.synchronize { SwissEphemeris::Native.swe_set_sid_mode(0, 0, 0) }

    assert_equal expected, SwissEphemeris.calc_ut(J2000, SwissEphemeris::MOON, sidereal: :lahiri).longitude
    assert_equal LAHIRI_J2000.round(4), SwissEphemeris.ayanamsa_ut(J2000).round(4)
  end

  test "threads calling at once get the same results as one thread" do
    jds = Array.new(50) { |i| J2000 + (i * 37.3) }
    calculate = lambda do |jd, i|
      sidereal = i.even? ? :lahiri : nil
      SwissEphemeris.calc_ut(jd, SwissEphemeris::MOON, sidereal:).longitude
    end
    expected = jds.each_with_index.map(&calculate)

    results = Array.new(4) do
      Thread.new do
        jds.each_with_index.map do |jd, i|
          SwissEphemeris.synchronize { SwissEphemeris::Native.swe_set_sid_mode(0, 0, 0) } if i % 7 == 0
          calculate.call(jd, i)
        end
      end
    end.map(&:value)

    results.each { |result| assert_equal expected, result }
  end

  test "a forked child opens the data files again before its first calculation" do
    jds = [ J2000, J2000 + 1000.25, J2000 - 30_000.5 ]
    moon = -> { jds.map { |jd| SwissEphemeris.calc_ut(jd, SwissEphemeris::MOON).longitude } }
    expected = moon.call # this process has its data files open now

    reopened, longitudes = in_forked_child do
      paths = []
      spy = Module.new do
        define_method(:swe_set_ephe_path) do |path|
          paths << path
          super(path)
        end
      end
      SwissEphemeris::Native.singleton_class.prepend(spy)
      [ paths, moon.call ]
    end

    assert_equal [ SwissEphemeris::EPHE_PATH ], reopened, "the child must open its own files, once"
    assert_equal expected, longitudes
    assert_equal expected, moon.call, "the child closing its copies must not disturb this process"
  end

  test "a missing library is reported with how to build it" do
    error = assert_raises(SwissEphemeris::LibraryNotFound) do
      SwissEphemeris.library_path({}, build_path: "/nonexistent/libswe.so")
    end
    assert_includes error.message, "/nonexistent/libswe.so"
    assert_includes error.message, "bin/rails swisseph:build"

    error = assert_raises(SwissEphemeris::LibraryNotFound) do
      SwissEphemeris.library_path({ "SWISSEPH_LIB" => "/nonexistent/other.so" })
    end
    assert_includes error.message, "SWISSEPH_LIB is /nonexistent/other.so"
  end

  test "SWISSEPH_LIB wins over the default build" do
    assert_equal __FILE__, SwissEphemeris.library_path({ "SWISSEPH_LIB" => __FILE__ }, build_path: "/nonexistent/libswe.so")
  end

  private
    # Runs the block in a forked child and returns what it returns, so a test can change the library's
    # state there without touching this process. The child never runs at_exit hooks (the test runner).
    def in_forked_child
      skip "fork is not available here" unless Process.respond_to?(:fork)

      reader, writer = IO.pipe(binmode: true) # Marshal data, never transcoded
      pid = fork do
        reader.close
        outcome = begin
          [ :ok, yield ]
        rescue Exception => e # rubocop:disable Lint/RescueException -- report anything, the child must exit!
          [ :raised, e.full_message(highlight: false) ]
        end
        writer.write(Marshal.dump(outcome))
      ensure
        exit!(0)
      end
      writer.close
      answer = reader.read
      flunk "the forked child exited without an answer" if answer.empty?
      status, value = Marshal.load(answer)
      flunk "the forked child raised:\n#{value}" if status == :raised
      value
    ensure
      reader&.close
      Process.wait(pid) if pid
    end
end
