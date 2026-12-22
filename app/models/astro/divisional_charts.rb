module Astro
  # Divisional charts (vargas): each sign is cut into parts, and each part is given a sign of its own.
  # Ported from divisional_charts.py on main, for the ten charts it calculates. As in the old app they
  # are worked out from the D1 longitudes when shown, not stored. Where the old code broke Parashara's
  # rules it is fixed, each in its own commit: D16 counts from Aries, Leo or Sagittarius.
  module DivisionalCharts
    # One body in a divisional chart: its sign, and its degree in that sign (its place in the part,
    # stretched to 30°).
    Position = Data.define(:sign_index, :degree) do
      def sign = Constants::SIGNS.fetch(sign_index)
      def sign_num = sign_index + 1
      def degree_formatted = Zodiac.format_degree(degree)

      def as_json(*)
        { "sign" => sign, "sign_num" => sign_num, "degree" => degree, "degree_formatted" => degree_formatted }
      end
    end

    # type: "D9" and so on. positions: name => Position, in the order of the longitudes given.
    Chart = Data.define(:type, :name, :signification, :positions) do
      def as_json(*)
        {
          "chart_type" => type, "name" => name, "signification" => signification,
          "positions" => positions.transform_values(&:as_json)
        }
      end
    end

    # type => [name, what it is read for], as the old code had them.
    TYPES = {
      "D1" => [ "Rasi", "Physical body, overall life" ],
      "D7" => [ "Saptamsa", "Children, progeny" ],
      "D9" => [ "Navamsa", "Spouse, dharma, fortune" ],
      "D10" => [ "Dasamsa", "Career, profession" ],
      "D12" => [ "Dwadasamsa", "Parents" ],
      "D16" => [ "Shodasamsa", "Vehicles, luxuries" ],
      "D20" => [ "Vimsamsa", "Spiritual practices" ],
      "D24" => [ "Chaturvimsamsa", "Education, learning" ],
      "D30" => [ "Trimsamsa", "Misfortunes, evils" ],
      "D60" => [ "Shashtiamsa", "Past life karma" ]
    }.freeze

    # The charts made of equal parts: the sign of a sign's first part, from the sign's index (0 is
    # Aries). Odd signs (Aries, Gemini, ...) have even indexes; index % 3 is 0 for movable signs, 1 for
    # fixed and 2 for dual.
    FIRST_PART = {
      "D1" => ->(sign) { sign },
      "D7" => ->(sign) { sign.even? ? sign : sign + 6 },  # odd signs from themselves, even from the 7th
      "D9" => ->(sign) { sign + [ 0, 8, 4 ][sign % 3] },  # movable from themselves, fixed from the 9th, dual from the 5th
      "D10" => ->(sign) { sign.even? ? sign : sign + 8 }, # odd signs from themselves, even from the 9th
      "D12" => ->(sign) { sign },
      "D16" => ->(sign) { [ 0, 4, 8 ][sign % 3] },        # movable from Aries, fixed from Leo, dual from Sagittarius
      "D20" => ->(sign) { [ 0, 8, 4 ][sign % 3] },        # movable from Aries, fixed from Sagittarius, dual from Leo
      "D24" => ->(sign) { sign.even? ? 4 : 3 },           # odd signs from Leo, even from Cancer
      "D60" => ->(sign) { sign }
    }.freeze

    # D30 has unequal parts: [where each ends, in degrees; its sign, counted on from the body's sign].
    TRIMSAMSA = {
      odd: [ [ 5, 0 ], [ 10, 6 ], [ 18, 8 ], [ 25, 2 ], [ 30, 4 ] ],
      even: [ [ 5, 4 ], [ 12, 2 ], [ 20, 8 ], [ 25, 6 ], [ 30, 0 ] ]
    }.freeze

    module_function

    # longitudes: name => sidereal longitude in degrees, such as a chart's planets and ascendant.
    def chart(type, longitudes)
      name, signification = TYPES.fetch(type) { raise unknown(type) }
      Chart.new(type:, name:, signification:, positions: longitudes.transform_values { position(type, it) }.freeze)
    end

    # type => Chart, for each type asked for (all ten by default).
    def all(longitudes, types = TYPES.keys)
      types.to_h { [ it, chart(it, longitudes) ] }
    end

    def position(type, longitude)
      sign = Zodiac.sign_index(longitude)
      degree = Zodiac.degree_in_sign(longitude)
      return trimsamsa(sign, degree) if type == "D30"

      first = FIRST_PART.fetch(type) { raise unknown(type) }.(sign)
      parts = type.delete_prefix("D").to_i
      span = 30.0 / parts
      Position.new(sign_index: (first + (degree / span).to_i) % 12, degree: (degree % span) * parts)
    end

    def trimsamsa(sign, degree)
      bands = TRIMSAMSA.fetch(sign.even? ? :odd : :even)
      _, offset = bands.find { |ends, _| degree < ends } || bands.last
      Position.new(sign_index: (sign + offset) % 12, degree: (degree % 1) * 30)
    end

    def unknown(type)
      ArgumentError.new("unknown divisional chart #{type.inspect}; known: #{TYPES.keys.join(", ")}")
    end

    private_class_method :trimsamsa, :unknown
  end
end
