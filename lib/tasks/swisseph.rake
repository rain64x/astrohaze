# Compiles the vendored Swiss Ephemeris (vendor/swisseph) into the shared library that
# SwissEphemeris loads. Nothing here needs Rails or the bundle, so the Docker builds run it on its own:
#   rake -f lib/tasks/swisseph.rake swisseph:build SWISSEPH_OUT=/usr/local/lib/libswe.so
namespace :swisseph do
  desc "Compile vendor/swisseph into libswe.so (SWISSEPH_OUT, default tmp/swisseph/libswe.so; CC to change the compiler)"
  task :build do
    root = File.expand_path("../..", __dir__)
    sources = Dir[File.join(root, "vendor/swisseph/*.c")].sort
    abort "No C sources found in #{File.join(root, 'vendor/swisseph')}" if sources.empty?

    out = ENV.fetch("SWISSEPH_OUT", "").then { |path| path.empty? ? File.join(root, "tmp/swisseph/libswe.so") : File.expand_path(path) }
    partial = "#{out}.#{Process.pid}.tmp"
    mkdir_p File.dirname(out), verbose: false

    # TLSOFF: by default the library keeps its state (ephemeris path, sidereal mode, open files) per
    # native thread. Ruby threads may move between native threads, so SwissEphemeris needs one state
    # for the whole process, guarded by its lock.
    begin
      sh ENV.fetch("CC", "cc"), "-O2", "-fPIC", "-shared", "-DTLSOFF", "-o", partial, *sources, "-lm"
      mv partial, out, verbose: false
    ensure
      rm_f partial, verbose: false
    end
    puts "Built #{out}"
  end
end
