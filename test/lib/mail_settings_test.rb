require "test_helper"

class MailSettingsTest < ActiveSupport::TestCase
  test "mail is off unless SMTP_ADDRESS is set" do
    assert_not MailSettings.configured?({})
    assert_not MailSettings.configured?({ "SMTP_ADDRESS" => "  " })
    assert MailSettings.configured?({ "SMTP_ADDRESS" => "smtp.example.com" })
  end

  test "smtp settings default to port 587 and no login" do
    assert_equal({ address: "smtp.example.com", port: 587, enable_starttls_auto: true },
      MailSettings.smtp({ "SMTP_ADDRESS" => " smtp.example.com " }))
  end

  test "smtp settings take the port and login when given" do
    settings = MailSettings.smtp({ "SMTP_ADDRESS" => "smtp.example.com", "SMTP_PORT" => "2525",
      "SMTP_USERNAME" => "me", "SMTP_PASSWORD" => "secret" })

    assert_equal 2525, settings[:port]
    assert_equal "me", settings[:user_name]
    assert_equal "secret", settings[:password]
    assert_equal :plain, settings[:authentication]
  end

  test "a port that is not a number is refused" do
    assert_raises(ArgumentError) { MailSettings.smtp({ "SMTP_ADDRESS" => "smtp.example.com", "SMTP_PORT" => "smtp" }) }
  end

  test "host and sender come from APP_HOST and MAIL_FROM, with defaults" do
    assert_equal "localhost", MailSettings.host({})
    assert_equal "astrohaze@localhost", MailSettings.from({})
    assert_equal "astrohaze@stars.example.org", MailSettings.from({ "APP_HOST" => "stars.example.org:8443" })
    assert_equal "Astrohaze <hi@example.org>", MailSettings.from({ "MAIL_FROM" => "Astrohaze <hi@example.org>" })
  end

  test "APP_HOST pasted as an address is cut down to host and port" do
    assert_equal "stars.example.org", MailSettings.host({ "APP_HOST" => "https://stars.example.org/" })
    assert_equal "stars.example.org:8443", MailSettings.host({ "APP_HOST" => " HTTP://stars.example.org:8443/charts?x=1 " })
    assert_equal "localhost", MailSettings.host({ "APP_HOST" => "https://" })
    assert_equal "astrohaze@stars.example.org", MailSettings.from({ "APP_HOST" => "https://stars.example.org:8443/" })
    assert_equal "astrohaze@[::1]", MailSettings.from({ "APP_HOST" => "[::1]:3000" })
  end
end
