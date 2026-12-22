module ApplicationHelper
  FLASH_ALERT_CLASSES = { "notice" => "alert-success", "alert" => "alert-error" }.freeze

  def signups_allowed?
    Rails.configuration.x.allow_signups
  end

  # Password reset works only when the server can send mail.
  def password_reset_available?
    Rails.configuration.x.mail_configured
  end

  # daisyUI alert class for a flash key; unknown keys get the neutral info style.
  def flash_alert_class(key)
    FLASH_ALERT_CLASSES.fetch(key.to_s, "alert-info")
  end
end
