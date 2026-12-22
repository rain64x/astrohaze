require "ffi"

module SwissEphemeris
  # The raw C functions. Call the SwissEphemeris module methods instead: they hold the lock, open the
  # ephemeris files and set the sidereal mode each calculation needs. Only code that already runs
  # inside SwissEphemeris.synchronize should call these directly.
  #
  # Loading this module opens the library, so a missing libswe.so stops the boot in production (where
  # the app is eager loaded) instead of failing on the first chart.
  module Native
    extend FFI::Library
    ffi_lib SwissEphemeris.library_path

    attach_function :swe_set_ephe_path, [ :string ], :void
    attach_function :swe_set_sid_mode, [ :int32, :double, :double ], :void
    attach_function :swe_julday, [ :int, :int, :int, :double, :int ], :double
    # xx: 6 doubles out; serr: 256 chars out.
    attach_function :swe_calc_ut, [ :double, :int32, :int32, :pointer, :pointer ], :int32
    # cusps: 13 doubles out (37 for system G); ascmc: 10 doubles out.
    attach_function :swe_houses_ex, [ :double, :int32, :double, :double, :int, :pointer, :pointer ], :int
    attach_function :swe_get_ayanamsa_ut, [ :double ], :double
    attach_function :swe_close, [], :void
    attach_function :swe_version, [ :pointer ], :string
  end
end
