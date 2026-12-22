module Astro
  # Arithmetic on sidereal ecliptic longitudes (degrees), done as the old Python code did it.
  module Zodiac
    module_function

    # The longitude reduced to 0 up to but not including 360. Float modulo turns a tiny negative number
    # into 360.0, which would be a thirteenth sign; that is 0°.
    def normalize(longitude)
      reduced = longitude % 360
      reduced >= 360 ? 0.0 : reduced
    end

    # 0 for Aries up to 11 for Pisces.
    def sign_index(longitude)
      (normalize(longitude) / 30).floor
    end

    def degree_in_sign(longitude)
      normalize(longitude) % 30
    end

    # "8°4'": whole degrees and whole minutes, both cut off rather than rounded and not padded, as the old
    # code wrote them.
    def format_degree(degree)
      "#{degree.to_i}°#{((degree % 1) * 60).to_i}'"
    end
  end
end
