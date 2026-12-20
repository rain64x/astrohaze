require "test_helper"

# Capybara 3.40 ends every test by asking Chrome to clear storage for the origin "*", which current
# Chrome rejects with "* is not a valid URL". Clear all cookies with a call Chrome still accepts instead.
# Remove this once a Capybara release fixes Capybara::Selenium::Driver::ChromeDriver#reset!.
module ChromeResetFix
  private
    def execute_cdp(cmd, params = {})
      return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

      super("Network.clearBrowserCookies")
    end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetFix)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Buttons that only have an icon are found by their aria-label.
  Capybara.enable_aria_label = true

  # localStorage is cleared with JavaScript between tests (the two options must differ for Capybara to
  # do that); cookies are cleared by ChromeResetFix above.
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ],
    options: { clear_local_storage: true, clear_session_storage: false } do |options|
    # Needed to run Chrome inside a container.
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
    # The dev image ships Debian's Chromium; CI uses the runner's Chrome.
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"].present?
  end
end
