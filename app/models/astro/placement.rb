module Astro
  # A graha or the ascendant placed in the rasi chart: its sidereal longitude, whether it is retrograde
  # (nil for the ascendant, which is a point and not a body) and its whole-sign house (1 to 12).
  Placement = Data.define(:longitude, :retrograde, :house) do
    def sign_index = Zodiac.sign_index(longitude)
    def sign = Constants::SIGNS[sign_index]
    def sign_num = sign_index + 1
    def degree = Zodiac.degree_in_sign(longitude)
    def degree_formatted = Zodiac.format_degree(degree)
    def nakshatra = Nakshatra.at(longitude)
    def retrograde? = retrograde == true

    # The old code's shape, plus retrograde (not for the ascendant) and house, both new.
    def as_json(*)
      {
        "longitude" => longitude, "sign" => sign, "sign_num" => sign_num, "degree" => degree,
        "degree_formatted" => degree_formatted, "nakshatra" => nakshatra.as_json,
        "retrograde" => retrograde, "house" => house
      }.compact
    end
  end
end
