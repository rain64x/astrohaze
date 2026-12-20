require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Buttons that only have an icon are found by their aria-label.
  Capybara.enable_aria_label = true

  # Capybara 3.40 resets Chrome with a DevTools call that current Chrome rejects ("* is not a valid URL").
  # Giving the two storage options different values makes it clear localStorage with JavaScript instead.
  RESET_OPTIONS = { clear_local_storage: true, clear_session_storage: false }.freeze

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ], options: RESET_OPTIONS do |options|
    # Needed to run Chrome inside a container.
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
    # The dev image ships Debian's Chromium; CI uses the runner's Chrome.
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"].present?
  end
end
