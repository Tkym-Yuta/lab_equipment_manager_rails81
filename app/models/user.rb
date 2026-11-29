class User < ApplicationRecord
    has_many :purchase_requests, dependent: :restrict_with_exception

    before_validation :downcase_email
    # バリデーション
    validates :name, presence: true, length: { maximum: 255 }
    validates :email, presence: true,
    length: { maximum: 255 },
    format: { with: URI::MailTo::EMAIL_REGEXP },
    uniqueness: { case_sensitive: false }
    has_secure_password
    validates :password, presence: true, length: { minimum: 8 }, allow_nil: true

    # 渡された文字列のハッシュ値を返す
    def self.digest(string)
      cost = ActiveModel::SecurePassword.min_cost ? BCrypt::Engine::MIN_COST : BCrypt::Engine.cost
      BCrypt::Password.create(string, cost: cost)
    end

    private
      # メールアドレスを全て小文字にする
      def downcase_email
        email&.downcase!
      end
end
