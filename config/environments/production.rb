Rails.application.configure do
  config.active_storage.service = :local
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.force_ssl = true
  config.log_level = :info
  config.log_tags = [:request_id]
  config.public_file_server.enabled = ENV["RAILS_SERVE_STATIC_FILES"].present?
  config.assets.compile = false if config.assets.respond_to?(:compile=)
  config.active_support.report_deprecations = false
end
