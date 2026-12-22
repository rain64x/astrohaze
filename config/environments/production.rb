require "active_support/core_ext/integer/time"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Without a SECRET_KEY_BASE in the environment, use the one bin/docker-entrypoint generated.
  secret_key_base_file = ENV["SECRET_KEY_BASE_FILE"].presence || Rails.root.join("storage/secret_key_base")
  secret_key_base_from_file = File.read(secret_key_base_file).strip if File.exist?(secret_key_base_file)
  if ENV["SECRET_KEY_BASE"].blank? && secret_key_base_from_file.present?
    config.secret_key_base = secret_key_base_from_file
  end

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # HTTPS is expected unless FORCE_SSL=false: every request is assumed to have arrived through a
  # reverse proxy that ends TLS, cookies are marked secure and browsers are told to use HTTPS only.
  # Over plain HTTP that breaks sign-in, because the browser drops the secure cookie. So set
  # FORCE_SSL=false to serve plain HTTP, for example on a home network without a proxy.
  config.assume_ssl = config.force_ssl = EnvFlag.fetch("FORCE_SSL", default: true)

  # Browsers that saw the site over HTTPS use only HTTPS for its host name for the next two years
  # (HSTS). Rails would extend that to every subdomain of the host, which may well serve other things
  # over plain HTTP, so it is limited to the host itself. Nothing is ever redirected to HTTPS: with
  # assume_ssl every request already counts as HTTPS, so the health check on /up keeps working.
  config.ssl_options = { hsts: { subdomains: false } }

  # Only Thruster, Docker's networks and TRUSTED_PROXIES may say who the visitor is (see
  # lib/trusted_proxies.rb), so nobody can pick their own address to get past the rate limits.
  config.action_dispatch.trusted_proxies = TrustedProxies.fetch

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue

  # Links in mails point at APP_HOST, never at the host a request came in on.
  config.action_mailer.default_url_options = { host: MailSettings.host, protocol: config.force_ssl ? "https" : "http" }

  # Mail is optional (see lib/mail_settings.rb). With SMTP_ADDRESS set, mails go out through that
  # server and a failed delivery is an error, so it shows up in the log instead of passing silently.
  # Without it nothing is sent, and the password reset pages are switched off.
  if MailSettings.configured?
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.smtp_settings = MailSettings.smtp
    config.action_mailer.raise_delivery_errors = true
  else
    config.action_mailer.perform_deliveries = false
  end

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
