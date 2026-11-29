# This file is used by Rack-based servers to start the application.

require_relative "config/environment"

run Rails.application
Rails.application.load_server

# PUBLIC_HOST = "local-webhook-apex-common.test.mfw.work"

# class ForwardedHost
#   def initialize(app) = @app = app
#   def call(env)
#     env["HTTP_X_FORWARDED_HOST"] = PUBLIC_HOST
#     env["SCRIPT_NAME"] = ENV["RAILS_RELATIVE_URL_ROOT"].to_s
#     @app.call(env)
#   end
# end
# use ForwardedHost

# run Rails.application
