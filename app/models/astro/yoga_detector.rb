module Astro
  # Finds the yogas (planetary combinations) in a rasi chart. Ported 1:1 from yoga_detector.py on main:
  # the same seven families, rules, texts and order, so the results match the golden fixtures. The old
  # simplifications are kept (Raja yoga ignores the Sun and Moon as lords; Neecha Bhanga only checks the
  # dispositor's kendra from the ascendant). Its bugs are fixed in their own commits: the Budhaditya
  # combustion check now measures the short way round, like every other orb, and Gaja Kesari counts
  # the houses from the Moon starting with the Moon's own.
  class YogaDetector
    KENDRA_HOUSES = [ 1, 4, 7, 10 ].freeze
    TRIKONA_HOUSES = [ 1, 5, 9 ].freeze
    WEALTH_HOUSES = [ 2, 5, 9, 11 ].freeze
    CONJUNCTION_ORB = 10.0
    BUDHADITYA_ORB = 15.0
    COMBUST_ORB = 3.0

    MAHAPURUSHAS = {
      "Mars" => [ "Ruchaka Yoga", "Courage, leadership, physical strength" ],
      "Mercury" => [ "Bhadra Yoga", "Intelligence, eloquence, learning" ],
      "Jupiter" => [ "Hamsa Yoga", "Wisdom, righteousness, spirituality" ],
      "Venus" => [ "Malavya Yoga", "Beauty, luxury, artistic talents" ],
      "Saturn" => [ "Sasa Yoga", "Authority, discipline, longevity" ]
    }.freeze

    CATEGORIES = %w[prosperity wealth intelligence mahapurusha cancellation other].freeze

    # One yoga, in the old code's shape.
    Yoga = Data.define(:name, :type, :description, :planets, :strength, :effects) do
      def category = CATEGORIES.include?(type.downcase) ? type.downcase : "other"

      def as_json(*)
        { "name" => name, "type" => type, "description" => description, "planets" => planets, "strength" => strength, "effects" => effects }
      end
    end

    attr_reader :yogas

    # chart: anything with planets (name => Placement, including "Ascendant") and houses (12 Houses),
    # such as an Astro::RasiChart.
    def initialize(chart)
      @planets = chart.planets
      @houses = chart.houses
      @yogas = [
        *raja_yogas, *dhana_yogas, *gaja_kesari_yogas, *pancha_mahapurusha_yogas,
        *neecha_bhanga_raja_yogas, *budhaditya_yogas, *chandra_mangala_yogas
      ].freeze
      freeze
    end

    # The old code's shape: the count, the list, and the list again by category.
    def as_json(*)
      {
        "total_yogas" => yogas.size,
        "all_yogas" => yogas.map(&:as_json),
        "by_category" => CATEGORIES.index_with { |category| yogas.select { it.category == category }.map(&:as_json) }
      }
    end

    private
      attr_reader :planets, :houses

      # Lords of kendras and trikonas (the Sun and Moon left out) in conjunction.
      def raja_yogas
        kendra_lords = house_lords(KENDRA_HOUSES).reject { |lord, _| %w[Sun Moon].include?(lord) }
        trikona_lords = house_lords(TRIKONA_HOUSES).reject { |lord, _| %w[Sun Moon].include?(lord) }

        kendra_lords.product(trikona_lords).filter_map do |(kendra_lord, kendra_house), (trikona_lord, trikona_house)|
          next if kendra_lord == trikona_lord || !conjunct?(kendra_lord, trikona_lord)

          Yoga.new(name: "Raja Yoga", type: "Prosperity",
            description: "Lord of #{kendra_house}th house (#{kendra_lord}) conjunct with lord of #{trikona_house}th house (#{trikona_lord})",
            planets: [ kendra_lord, trikona_lord ], strength: "Strong",
            effects: "Power, authority, success, prosperity, recognition")
        end
      end

      # Lords of the 2nd, 5th, 9th and 11th houses in conjunction.
      def dhana_yogas
        house_lords(WEALTH_HOUSES).combination(2).filter_map do |(lord1, house1), (lord2, house2)|
          next if lord1 == lord2 || !conjunct?(lord1, lord2)

          Yoga.new(name: "Dhana Yoga", type: "Wealth",
            description: "Lord of #{house1}th house (#{lord1}) conjunct with lord of #{house2}th house (#{lord2})",
            planets: [ lord1, lord2 ], strength: "Moderate",
            effects: "Wealth accumulation, financial prosperity, material success")
        end
      end

      # Jupiter in a kendra from the Moon: the 1st, 4th, 7th or 10th house counted from the Moon's, the
      # Moon's own being the 1st. (The old code counted one off and found the 2nd, 5th, 8th and 11th.)
      def gaja_kesari_yogas
        distance = ((planets.fetch("Jupiter").house - planets.fetch("Moon").house) % 12) + 1
        return [] unless KENDRA_HOUSES.include?(distance)

        [ Yoga.new(name: "Gaja Kesari Yoga", type: "Prosperity",
            description: "Jupiter in #{distance.ordinalize} house from Moon (Kendra position)",
            planets: %w[Jupiter Moon], strength: "Very Strong",
            effects: "Wisdom, wealth, good character, respect, leadership qualities, longevity") ]
      end

      # Mars, Mercury, Jupiter, Venus or Saturn in a kendra, in its own or exaltation sign.
      def pancha_mahapurusha_yogas
        MAHAPURUSHAS.filter_map do |planet, (name, qualities)|
          placement = planets.fetch(planet)
          next unless KENDRA_HOUSES.include?(placement.house)
          next unless Constants::OWN_SIGNS.fetch(planet).include?(placement.sign) || Constants::EXALTATION[planet] == placement.sign

          Yoga.new(name:, type: "Mahapurusha",
            description: "#{planet} in #{placement.sign} (own/exaltation) in #{placement.house}th house (Kendra)",
            planets: [ planet ], strength: "Very Strong", effects: qualities)
        end
      end

      # A debilitated planet whose sign's lord stands in a kendra.
      def neecha_bhanga_raja_yogas
        planets.except("Rahu", "Ketu", "Ascendant").filter_map do |planet, placement|
          next unless Constants::DEBILITATION[planet] == placement.sign

          lord = Constants::SIGN_LORDS.fetch(placement.sign)
          next unless KENDRA_HOUSES.include?(planets.fetch(lord).house)

          Yoga.new(name: "Neecha Bhanga Raja Yoga", type: "Cancellation",
            description: "#{planet} debilitated in #{placement.sign}, but cancelled by #{lord} in Kendra",
            planets: [ planet, lord ], strength: "Strong",
            effects: "Transformation of weakness into strength, unexpected rise, overcoming obstacles")
        end
      end

      # The Sun and Mercury within 15°; weak when Mercury is combust, within 3° of the Sun. (The old code
      # measured that 3° without wrapping round 0°, so Sun at 359° and Mercury at 1° was not combust.)
      def budhaditya_yogas
        return [] unless conjunct?("Sun", "Mercury", BUDHADITYA_ORB)

        combust = separation("Sun", "Mercury") < COMBUST_ORB
        effects = "Intelligence, learning, communication skills"
        effects += ", but Mercury is combust (weakened)" if combust
        [ Yoga.new(name: "Budhaditya Yoga", type: "Intelligence",
            description: "Sun and Mercury conjunction in #{planets.fetch("Sun").sign}",
            planets: %w[Sun Mercury], strength: combust ? "Weak (Combust)" : "Moderate", effects:) ]
      end

      # The Moon and Mars in conjunction.
      def chandra_mangala_yogas
        return [] unless conjunct?("Moon", "Mars")

        [ Yoga.new(name: "Chandra Mangala Yoga", type: "Wealth",
            description: "Moon and Mars conjunction in #{planets.fetch("Moon").sign}",
            planets: %w[Moon Mars], strength: "Moderate",
            effects: "Wealth through property, mother, courage with emotions") ]
      end

      # [lord, house] for each house number, in the order given.
      def house_lords(numbers)
        numbers.map { |number| [ Constants::SIGN_LORDS.fetch(houses.fetch(number - 1).sign), number ] }
      end

      def conjunct?(planet1, planet2, orb = CONJUNCTION_ORB)
        separation(planet1, planet2) <= orb
      end

      # Degrees between two planets, measured the short way round the zodiac (0 to 180).
      def separation(planet1, planet2)
        difference = (planets.fetch(planet1).longitude - planets.fetch(planet2).longitude).abs
        difference > 180 ? 360 - difference : difference
      end
  end
end
