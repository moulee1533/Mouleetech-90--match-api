class OtpVerification < ApplicationRecord
  PURPOSES = %w[register reset_password].freeze
  MAX_ATTEMPTS = 5
  OTP_TTL = 5.minutes
  TOKEN_TTL = 10.minutes

  validates :phone, presence: true
  validates :purpose, inclusion: { in: PURPOSES }
  validates :code_digest, presence: true
  validates :expires_at, presence: true

  scope :active_for, ->(phone, purpose) {
    where(phone: phone, purpose: purpose, consumed_at: nil)
      .order(created_at: :desc)
  }

  def expired?
    expires_at <= Time.current
  end

  def locked?
    attempts >= MAX_ATTEMPTS
  end

  def verified?
    verified_at.present?
  end

  def consumed?
    consumed_at.present?
  end
end
