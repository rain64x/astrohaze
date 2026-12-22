require "ipaddr"

# The addresses that may tell the app, in an X-Forwarded-For header, who the visitor really is.
#
# Rails trusts every private address by default (10.x, 172.16-31.x, 192.168.x and more). On a home
# network that lets any device put another address in the header, and so get past the rate limits on
# sign-in, sign-up and password reset, which count per address. Only these are trusted instead:
#
#   127.0.0.1 and ::1  Thruster, the proxy inside the container, which hands every request to Rails
#   172.16.0.0/12      Docker's own networks, where a reverse proxy on this machine or in a container
#                      connects from
#   TRUSTED_PROXIES    more addresses or ranges, comma-separated, e.g. a proxy on another machine
#
# Loaded by hand from config/application.rb, like EnvFlag.
module TrustedProxies
  DEFAULT = %w[ 127.0.0.0/8 ::1 172.16.0.0/12 ].freeze

  class InvalidValue < ArgumentError; end

  def self.fetch(env = ENV)
    extra = env["TRUSTED_PROXIES"].to_s.split(",").map(&:strip).reject(&:empty?)
    (DEFAULT + extra).map { |range| IPAddr.new(range) }
  rescue IPAddr::Error
    raise InvalidValue, "TRUSTED_PROXIES=#{env["TRUSTED_PROXIES"].inspect} is not understood. " \
      "Use addresses or ranges separated by commas, such as 192.168.1.10,10.0.0.0/8."
  end
end
