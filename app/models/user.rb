class User < ApplicationRecord
  has_many :purchase_requests, dependent: :restrict_with_exception
  has_secure_password

  before_validation :normalize_email

  validates :name, presence: true, length: { maximum: 255 }
  validates :email, presence: true, length: { maximum: 255 },
            format: { with: URI::MailTo::EMAIL_REGEXP },
            uniqueness: { case_sensitive: false }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :admin, inclusion: { in: [true, false] }

  private

  def normalize_email
    self.email = email.strip.downcase if email.present?
  end
end
