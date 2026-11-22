Rails.application.config.filter_parameters += [:password, :password_confirmation,
  :password_digest, :initial_password, :token, :secret, :LAB_DB_PASSWORD]
