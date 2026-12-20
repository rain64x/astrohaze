module ApplicationHelper
  FLASH_ALERT_CLASSES = { "notice" => "alert-success", "alert" => "alert-error" }.freeze

  def signups_allowed?
    Rails.configuration.x.allow_signups
  end

  # daisyUI alert class for a flash key; unknown keys get the neutral info style.
  def flash_alert_class(key)
    FLASH_ALERT_CLASSES.fetch(key.to_s, "alert-info")
  end
end
