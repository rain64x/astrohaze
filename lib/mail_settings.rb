# Reads the optional mail settings from the environment. Mail is off unless SMTP_ADDRESS is set.
#
#   SMTP_ADDRESS   the mail server, e.g. smtp.example.com. Setting it turns mail on.
#   SMTP_PORT      default 587. On 465 the connection is encrypted from the start (implicit TLS);
#                  on any other port STARTTLS is used when the server offers it
#   SMTP_USERNAME  and SMTP_PASSWORD: leave both out for a server that needs no login. With a
#                  login the connection must be encrypted, so the password never travels in the clear
#   MAIL_FROM      the sender; default astrohaze@<the host in APP_HOST>
#   APP_HOST       where people reach the site, used for links in mails; default localhost.
#                  May include a port, e.g. localhost:3000. A pasted address such as
#                  https://stars.example.org/ is cut down to stars.example.org
#
# Loaded by hand from config/application.rb, like EnvFlag, because it is needed before autoloading.
module MailSettings
  DEFAULT_PORT = 587
  IMPLICIT_TLS_PORT = 465

  class InvalidValue < ArgumentError; end

  def self.configured?(env = ENV)
    env["SMTP_ADDRESS"].to_s.strip.present?
  end

  def self.smtp(env = ENV)
    settings = { address: env["SMTP_ADDRESS"].to_s.strip, port: port(env) }
    login = env["SMTP_USERNAME"].present?

    if settings[:port] == IMPLICIT_TLS_PORT
      settings[:tls] = true
    elsif login
      settings[:enable_starttls] = :always
    else
      settings[:enable_starttls_auto] = true
    end

    if login
      settings.merge!(user_name: env["SMTP_USERNAME"], password: env["SMTP_PASSWORD"], authentication: :plain)
    end

    settings
  end

  def self.port(env = ENV)
    value = env["SMTP_PORT"].to_s.strip
    return DEFAULT_PORT if value.empty?

    Integer(value, 10)
  rescue ArgumentError
    raise InvalidValue, "SMTP_PORT=#{env["SMTP_PORT"].inspect} is not understood. Use a port number such as 587."
  end

  def self.host(env = ENV)
    # Only host and port are kept: a scheme or a path here would end up inside every mail link.
    env["APP_HOST"].to_s.strip.sub(%r{\A[a-z][a-z0-9+.-]*://}i, "").sub(%r{/.*\z}m, "").presence || "localhost"
  end

  def self.from(env = ENV)
    env["MAIL_FROM"].to_s.strip.presence || "astrohaze@#{host(env).sub(/:\d+\z/, "")}"
  end
end
