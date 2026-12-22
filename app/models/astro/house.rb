module Astro
  # A whole-sign house: house 1 is the ascendant's sign, and each house after it the next sign.
  House = Data.define(:number, :sign_index) do
    def sign = Constants::SIGNS[sign_index]
    def sign_num = sign_index + 1

    # The old code's shape, as stored in the chart JSON.
    def as_json(*)
      {
        "house" => number, "sign" => sign, "sign_num" => sign_num,
        "degree_start" => sign_index * 30, "degree_end" => (sign_index + 1) * 30
      }
    end
  end
end
