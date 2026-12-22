module Astro
  # Suggests the IANA time zone of a birth place, for the birth form to preselect. The person sees it and
  # can change it.
  #
  # No maintained gem maps coordinates to a zone (timezone_finder was last released in 2017, wheretz in
  # 2021, both with stale borders). So this reads zone.tab from the system's tzdata: every country's
  # zones, each with its main city. Among the zones of the place's country, when it is known, it picks
  # the one whose main city is nearest. That is right for every country with a single zone. Near a zone
  # border inside a large country (United States, Brazil, Russia, Australia) it can be wrong, which is
  # why the form must show it.
  #
  # zone.tab, not zone1970.tab (which TZInfo::Country reads): since 2022 zone1970.tab gives some countries
  # a zone merged into another country's (Iceland gets Africa/Abidjan), and only the country's own zone
  # keeps its offsets before 1970.
  module TimeZones
    # One line of zone.tab. latitude and longitude: the zone's main city, in degrees.
    Zone = Data.define(:country_code, :identifier, :latitude, :longitude)

    ISO6709 = /\A([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?\z/

    class << self
      # latitude and longitude in degrees, north and east positive. country_code: ISO 3166 alpha-2,
      # either case; nil or unknown means search every zone.
      def suggest(latitude:, longitude:, country_code: nil)
        latitude = coordinate(latitude, 90, "latitude")
        longitude = coordinate(longitude, 180, "longitude")

        code = country_code.to_s.upcase
        candidates = zones.select { |zone| zone.country_code == code }.presence || zones
        candidates.min_by { |zone| angle_between(latitude, longitude, zone.latitude, zone.longitude) }.identifier
      end

      # Every zone of zone.tab, or of TZInfo's country data where there is no zoneinfo directory
      # (Windows, with the tzinfo-data gem).
      def zones
        @zones ||= load_zones.freeze
      end

      private
        def load_zones
          source = TZInfo::DataSource.get
          path = File.join(source.zoneinfo_dir, "zone.tab") if source.respond_to?(:zoneinfo_dir)
          return parse_zone_tab(File.read(path)) if path && File.file?(path)

          TZInfo::Country.all.flat_map do |country|
            country.zone_info.map { |zone| Zone.new(country.code, zone.identifier, zone.latitude.to_f, zone.longitude.to_f) }
          end
        end

        # Lines: country code, coordinates (ISO 6709), zone identifier, optional comment; # starts a comment.
        def parse_zone_tab(text)
          text.each_line.filter_map do |line|
            next if line.start_with?("#") || line.strip.empty?

            code, coordinates, identifier = line.chomp.split("\t")
            latitude, longitude = iso6709(coordinates)
            Zone.new(code, identifier, latitude, longitude)
          end
        end

        def iso6709(text)
          lat_sign, lat_d, lat_m, lat_s, lon_sign, lon_d, lon_m, lon_s = text.match(ISO6709).captures
          [ degrees(lat_sign, lat_d, lat_m, lat_s), degrees(lon_sign, lon_d, lon_m, lon_s) ]
        end

        def degrees(sign, whole, minutes, seconds)
          value = whole.to_i + (minutes.to_i / 60.0) + (seconds.to_i / 3600.0)
          sign == "-" ? -value : value
        end

        # Central angle between two points (haversine), in radians. Only used to compare distances.
        def angle_between(lat1, lon1, lat2, lon2)
          phi1, phi2 = lat1 * Math::PI / 180, lat2 * Math::PI / 180
          dphi = phi2 - phi1
          dlambda = (lon2 - lon1) * Math::PI / 180
          a = (Math.sin(dphi / 2)**2) + (Math.cos(phi1) * Math.cos(phi2) * (Math.sin(dlambda / 2)**2))
          2 * Math.asin(Math.sqrt(a.clamp(0.0, 1.0)))
        end

        def coordinate(value, limit, name)
          degrees = Float(value) if value.is_a?(Numeric)
          return degrees if degrees&.finite? && degrees.abs <= limit

          raise ArgumentError, "#{name} must be a number from -#{limit} to #{limit}, got #{value.inspect}"
        end
    end
  end
end
