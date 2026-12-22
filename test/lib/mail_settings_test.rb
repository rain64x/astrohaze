require "test_helper"

class MailSettingsTest < ActiveSupport::TestCase
  SERVER = { "SMTP_ADDRESS" => "smtp.example.com" }.freeze
  LOGIN = { "SMTP_USERNAME" => "me", "SMTP_PASSWORD" => "secret" }.freeze

  test "mail is off unless SMTP_ADDRESS is set" do
    assert_not MailSettings.configured?({})
    assert_not MailSettings.configured?({ "SMTP_ADDRESS" => "  " })
    assert MailSettings.configured?(SERVER)
  end

  test "smtp settings default to port 587 and no login" do
    assert_equal({ address: "smtp.example.com", port: 587, enable_starttls_auto: true },
      MailSettings.smtp({ "SMTP_ADDRESS" => " smtp.example.com " }))
  end

  test "smtp settings take the port and login when given, and a login requires STARTTLS" do
    settings = MailSettings.smtp(SERVER.merge(LOGIN, "SMTP_PORT" => "2525"))

    assert_equal 2525, settings[:port]
    assert_equal "me", settings[:user_name]
    assert_equal "secret", settings[:password]
    assert_equal :plain, settings[:authentication]
    assert_equal :always, settings[:enable_starttls]
    assert_not settings.key?(:enable_starttls_auto)
  end

  test "port 465 uses implicit TLS instead of STARTTLS" do
    settings = MailSettings.smtp(SERVER.merge(LOGIN, "SMTP_PORT" => "465"))

    assert_equal true, settings[:tls]
    assert_not settings.key?(:enable_starttls)
    assert_not settings.key?(:enable_starttls_auto)
  end

  test "SMTP_TLS switches implicit TLS on for another port, or off for 465" do
    assert_equal true, MailSettings.smtp(SERVER.merge("SMTP_PORT" => "2465", "SMTP_TLS" => "true"))[:tls]
    assert_not MailSettings.smtp(SERVER.merge("SMTP_PORT" => "465", "SMTP_TLS" => "false")).key?(:tls)
  end

  test "the mail gem opens the connection the way the settings say" do
    assert session("SMTP_PORT" => "465").tls?
    assert session(LOGIN).starttls_always?
    assert session.starttls_auto?
    assert_not session.tls?
  end

  test "certificates are checked unless SMTP_VERIFY_TLS is false" do
    assert_not MailSettings.smtp(SERVER).key?(:openssl_verify_mode)

    settings = MailSettings.smtp(SERVER.merge("SMTP_VERIFY_TLS" => "false"))
    assert_equal "none", settings[:openssl_verify_mode]
    assert_equal OpenSSL::SSL::VERIFY_NONE, Mail::SMTP.new(settings).send(:ssl_context).verify_mode
  end

  test "settings that cannot work are refused, naming the setting" do
    {
      { "SMTP_PORT" => "smtp" } => "SMTP_PORT",
      { "SMTP_PORT" => "70000" } => "SMTP_PORT",
      { "SMTP_PORT" => "0" } => "SMTP_PORT",
      { "SMTP_USERNAME" => "me" } => "SMTP_PASSWORD",
      { "SMTP_PASSWORD" => "secret" } => "SMTP_USERNAME",
      { "SMTP_ADDRESS" => "smtp://smtp.example.com" } => "SMTP_ADDRESS",
      { "SMTP_ADDRESS" => "smtp.example.com:587" } => "SMTP_ADDRESS",
      { "SMTP_TLS" => "maybe" } => "SMTP_TLS"
    }.each do |env, setting|
      error = assert_raises(ArgumentError, env.inspect) { MailSettings.smtp(SERVER.merge(env)) }
      assert_match setting, error.message
    end
  end

  test "host and sender come from APP_HOST and MAIL_FROM, with defaults" do
    assert_equal "localhost:3000", MailSettings.host({})
    assert_equal "astrohaze@localhost", MailSettings.from({})
    assert_equal "astrohaze@stars.example.org", MailSettings.from({ "APP_HOST" => "stars.example.org:8443" })
    assert_equal "Astrohaze <hi@example.org>", MailSettings.from({ "MAIL_FROM" => "Astrohaze <hi@example.org>" })
  end

  test "the sender defaults to the mail login when that is an email address" do
    assert_equal "me@example.org", MailSettings.from({ "SMTP_USERNAME" => "me@example.org", "APP_HOST" => "stars.example.org" })
    assert_equal "astrohaze@stars.example.org", MailSettings.from({ "SMTP_USERNAME" => "apikey", "APP_HOST" => "stars.example.org" })
  end

  test "an IP address in APP_HOST does not end up in the sender" do
    assert_equal "astrohaze@localhost", MailSettings.from({ "APP_HOST" => "192.168.1.10:3000" })
    assert_equal "astrohaze@localhost", MailSettings.from({ "APP_HOST" => "[::1]:3000" })
  end

  test "APP_HOST pasted as an address is cut down to host and port" do
    assert_equal "stars.example.org", MailSettings.host({ "APP_HOST" => "https://stars.example.org/" })
    assert_equal "stars.example.org:8443", MailSettings.host({ "APP_HOST" => " HTTP://stars.example.org:8443/charts?x=1 " })
    assert_equal "localhost:3000", MailSettings.host({ "APP_HOST" => "https://" })
    assert_equal "astrohaze@stars.example.org", MailSettings.from({ "APP_HOST" => "https://stars.example.org:8443/" })
  end

  private
    # The Net::SMTP object the mail gem builds from the settings. Nothing is connected.
    def session(env = {})
      Mail::SMTP.new(MailSettings.smtp(SERVER.merge(env))).send(:build_smtp_session)
    end
end
