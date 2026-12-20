require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "flash_alert_class maps notice and alert, and falls back to info" do
    assert_equal "alert-success", flash_alert_class(:notice)
    assert_equal "alert-error", flash_alert_class("alert")
    assert_equal "alert-info", flash_alert_class(:other)
  end
end
