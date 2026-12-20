require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ] do |options|
    # Needed to run Chrome inside a container.
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
    # The dev image ships Debian's Chromium; CI uses the runner's Chrome.
    options.binary = ENV["CHROME_BIN"] if ENV["CHROME_BIN"].present?
  end
end
