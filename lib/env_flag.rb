# Reads on/off settings from environment variables.
#
# A switch such as ALLOW_SIGNUPS must not be guessed: "no" or "False" silently counting as "on" would
# leave registration open. Unknown values stop the app from booting instead.
module EnvFlag
  TRUE_VALUES = %w[ true 1 yes on ].freeze
  FALSE_VALUES = %w[ false 0 no off ].freeze

  class InvalidValue < ArgumentError; end

  # Returns true or false for the variable +name+. An unset or empty variable gives +default+.
  def self.fetch(name, default:, env: ENV)
    value = env[name].to_s.strip.downcase

    if value.empty?
      default
    elsif TRUE_VALUES.include?(value)
      true
    elsif FALSE_VALUES.include?(value)
      false
    else
      raise InvalidValue, "#{name}=#{env[name].inspect} is not understood. Use true or false."
    end
  end
end
