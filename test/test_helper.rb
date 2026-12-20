ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "test_helpers/session_test_helper"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Rate limits are counted in the cache; start every test from zero.
    setup { Rails.cache.clear }

    # Run the block with sign-ups switched on or off, then restore the setting.
    def with_signups(allowed)
      original = Rails.configuration.x.allow_signups
      Rails.configuration.x.allow_signups = allowed
      yield
    ensure
      Rails.configuration.x.allow_signups = original
    end
  end
end
