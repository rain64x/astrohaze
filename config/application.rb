require_relative "boot"
require_relative "../lib/env_flag"
require_relative "../lib/mail_settings"
require_relative "../lib/trusted_proxies"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Astrohaze
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # No image variants are made, so the image_processing gem is not needed. Saying so stops the
    # warning that every bin/rails command would otherwise print.
    config.active_storage.variant_processor = :disabled

    # Self-hosters can close registration with ALLOW_SIGNUPS=false once their own accounts exist.
    # A value that is neither on nor off stops the boot, so a typo can't leave registration open.
    config.x.allow_signups = EnvFlag.fetch("ALLOW_SIGNUPS", default: true)

    # Password reset needs mail. It is on when SMTP_ADDRESS is set (see lib/mail_settings.rb);
    # development and test switch it on in their own files.
    config.x.mail_configured = MailSettings.configured?
    config.action_mailer.default_options = { from: MailSettings.from }
  end
end
