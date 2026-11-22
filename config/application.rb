require_relative "boot"
require "rails/all"
Bundler.require(*Rails.groups)

module LabEquipmentManager
  class Application < Rails::Application
    config.load_defaults 8.1
    config.time_zone = "Tokyo"
    config.i18n.default_locale = :ja
    config.i18n.available_locales = [:ja, :en]
    config.generators.system_tests = nil
  end
end
