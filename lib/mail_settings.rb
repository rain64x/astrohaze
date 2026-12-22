# Reads the optional mail settings from the environment. Mail is off unless SMTP_ADDRESS is set.
#
#   SMTP_ADDRESS     the mail server, e.g. smtp.example.com. Setting it turns mail on. A mail server
#                    on the Docker host is host.docker.internal (docker-compose.yml maps that name)
#   SMTP_PORT        default 587
#   SMTP_USERNAME    and SMTP_PASSWORD: both, or neither for a server that needs no login. With a
#                    login the connection must be encrypted, so the password never travels in the clear
#   SMTP_TLS         true: encrypted from the start (implicit TLS). Default: only on port 465. Without
#                    it, STARTTLS is used: always with a login, when the server offers it without one
#   SMTP_VERIFY_TLS  false: accept a certificate that cannot be checked, such as the self-signed one
#                    of a mail server on your own network. Default true
#   MAIL_FROM        the sender. Default: SMTP_USERNAME if it is an email address, else
#                    astrohaze@<the host in APP_HOST>. Mail providers only send from addresses the
#                    account may use, so set it when the default is not one of those
#   APP_HOST         where people reach the site, used for links in mails; default localhost:3000.
#                    May include a port. A pasted address such as https://stars.example.org/ is cut
#                    down to stars.example.org
#
# A value that cannot work stops the boot with a message that names the setting, as EnvFlag does,
# instead of failing on every mail later. Loaded by hand from config/application.rb, like EnvFlag,
# because it is needed before autoloading.
module MailSettings
  DEFAULT_PORT = 587
  IMPLICIT_TLS_PORT = 465
  DEFAULT_HOST = "localhost:3000".freeze

  class InvalidValue < ArgumentError; end

  def self.configured?(env = ENV)
    env["SMTP_ADDRESS"].to_s.strip.present?
  end

  def self.smtp(env = ENV)
    settings = { address: address(env), port: port(env) }
    user_name, password = login(env)

    if EnvFlag.fetch("SMTP_TLS", default: settings[:port] == IMPLICIT_TLS_PORT, env: env)
      settings[:tls] = true
    elsif user_name
      settings[:enable_starttls] = :always
    else
      settings[:enable_starttls_auto] = true
    end

    settings[:openssl_verify_mode] = "none" unless EnvFlag.fetch("SMTP_VERIFY_TLS", default: true, env: env)
    settings.merge!(user_name: user_name, password: password, authentication: :plain) if user_name

    settings
  end

  def self.address(env = ENV)
    value = env["SMTP_ADDRESS"].to_s.strip
    # A scheme, a path or a port here would be looked up as part of the server's name.
    if value.include?("/") || value.match?(/\A[^:\[\]]+:\d*\z/)
      raise InvalidValue, "SMTP_ADDRESS=#{env["SMTP_ADDRESS"].inspect} is not understood. " \
        "Give only the server's name, such as smtp.example.com, and its port in SMTP_PORT."
    end

    value
  end

  def self.port(env = ENV)
    value = env["SMTP_PORT"].to_s.strip
    return DEFAULT_PORT if value.empty?

    Integer(value, 10).tap { |port| raise ArgumentError unless (1..65535).cover?(port) }
  rescue ArgumentError
    raise InvalidValue, "SMTP_PORT=#{env["SMTP_PORT"].inspect} is not understood. Use a port number such as 587."
  end

  # The user name and password, or nil for a server that needs no login.
  def self.login(env = ENV)
    user_name = env["SMTP_USERNAME"].presence
    password = env["SMTP_PASSWORD"].presence
    return [ user_name, password ] if user_name && password
    return if user_name.nil? && password.nil?

    raise InvalidValue, "Only one of SMTP_USERNAME and SMTP_PASSWORD is set. Set both, or neither for a mail server that needs no login."
  end

  def self.host(env = ENV)
    # Only host and port are kept: a scheme or a path here would end up inside every mail link.
    env["APP_HOST"].to_s.strip.sub(%r{\A[a-z][a-z0-9+.-]*://}i, "").sub(%r{/.*\z}m, "").presence || DEFAULT_HOST
  end

  def self.from(env = ENV)
    explicit = env["MAIL_FROM"].to_s.strip.presence
    return explicit if explicit

    user_name = env["SMTP_USERNAME"].to_s.strip
    return user_name if user_name.match?(URI::MailTo::EMAIL_REGEXP)

    # An address needs a name after the @. An IP address there must be written in brackets, which
    # mail servers hardly accept, so it falls back to localhost.
    domain = host(env).sub(/:\d+\z/, "")
    domain = "localhost" if domain.start_with?("[") || domain.match?(/\A\d+(\.\d+){3}\z/)
    "astrohaze@#{domain}"
  end
end
