source "https://rubygems.org"

# Rails 8.1系のセキュリティ修正版を使用。8.2以降へは自動更新しない。
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "mysql2", "~> 0.5.7"
gem "puma", "~> 7.2"
gem "bcrypt", "~> 3.1.22" # Rails Tutorialのhas_secure_password
gem "propshaft", "~> 1.0" # Rails 8のアセットパイプライン
gem "bootsnap", require: false

group :development, :test do
  gem "debug"
  gem "faker", "~> 3.8" # Rails Tutorialでも使われるテストデータ生成Gem
end

group :test do
  gem "minitest-reporters", "~> 1.8" # Rails Tutorialと同じMinitestレポーター
end
