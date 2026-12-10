require "digest"

class OtpService
  class Error < StandardError
    attr_reader :code, :status

    def initialize(message, code: "otp_error", status: :unprocessable_content)
      super(message)
      @code = code
      @status = status
    end
  end

  RESEND_COOLDOWN = 30.seconds
  TEST_CODE = "123456"

  class << self
    # Hardcoded OTP is only accepted for phone numbers listed in OTP_TEST_PHONES
    # (comma-separated). Every other number needs real SMS delivery (MSG91, not wired yet).
    def test_phone?(phone)
      return false if phone.blank?

      ENV.fetch("OTP_TEST_PHONES", "")
         .split(",")
         .map { |p| User.normalize_phone_value(p.strip) }
         .reject(&:blank?)
         .include?(phone)
    end

    def send_otp(phone:, purpose:)
      normalized = User.normalize_phone_value(phone)
      raise Error.new("Enter a valid 10-digit phone number", code: "invalid_phone") if normalized.blank? || normalized.length < 10
      raise Error.new("Invalid OTP purpose", code: "invalid_purpose") unless OtpVerification::PURPOSES.include?(purpose)

      existing_user = User.find_by(phone: normalized)
      if purpose == "register" && existing_user.present?
        raise Error.new("This phone number is already registered", code: "phone_exists", status: :conflict)
      end
      if purpose == "reset_password" && existing_user.blank?
        raise Error.new("No account found with this phone number", code: "phone_not_found", status: :not_found)
      end

      # SMS is not integrated yet: only allowlisted test numbers can get a code.
      unless test_phone?(normalized)
        raise Error.new(
          "SMS delivery is not set up yet. Please try again later.",
          code: "sms_unavailable",
          status: :service_unavailable
        )
      end

      recent = OtpVerification.active_for(normalized, purpose).first
      if recent.present? && recent.created_at > RESEND_COOLDOWN.ago
        wait = (RESEND_COOLDOWN - (Time.current - recent.created_at)).ceil
        raise Error.new("Please wait #{wait}s before requesting another code", code: "rate_limited", status: :too_many_requests)
      end

      code = TEST_CODE
      OtpVerification.create!(
        phone: normalized,
        purpose: purpose,
        code_digest: digest(normalized, purpose, code),
        expires_at: OtpVerification::OTP_TTL.from_now
      )

      {
        message: "OTP sent",
        phone: normalized,
        purpose: purpose,
        expires_in: OtpVerification::OTP_TTL.to_i,
        resend_in: RESEND_COOLDOWN.to_i
      }
    end

    def verify_otp(phone:, purpose:, code:)
      normalized = User.normalize_phone_value(phone)
      cleaned_code = code.to_s.gsub(/\D/, "")
      raise Error.new("Enter the 6-digit code", code: "invalid_code") if cleaned_code.length != 6

      record = OtpVerification.active_for(normalized, purpose).first
      raise Error.new("That code isn't right or has expired. Tap Resend for a new one.", code: "otp_invalid") if record.blank?

      if record.expired?
        raise Error.new("That code has expired. Tap Resend for a new one.", code: "otp_expired")
      end

      if record.locked?
        raise Error.new("Too many incorrect attempts. Tap Resend for a new code.", code: "otp_locked")
      end

      expected = digest(normalized, purpose, cleaned_code)
      unless ActiveSupport::SecurityUtils.secure_compare(record.code_digest, expected)
        record.increment!(:attempts)
        raise Error.new("That code isn't right or has expired. Tap Resend for a new one.", code: "otp_invalid")
      end

      token_jti = SecureRandom.uuid
      record.update!(verified_at: Time.current, token_jti: token_jti)

      token = JsonWebToken.encode(
        typ: "otp_verified",
        phone: normalized,
        purpose: purpose,
        jti: token_jti
      )

      {
        verified: true,
        otp_token: token,
        expires_in: OtpVerification::TOKEN_TTL.to_i
      }
    end

    def consume_token!(otp_token:, phone:, purpose:)
      normalized = User.normalize_phone_value(phone)
      decoded = JsonWebToken.decode(otp_token.to_s)
      if decoded.blank? || decoded[:typ] != "otp_verified" || decoded[:phone] != normalized || decoded[:purpose] != purpose
        raise Error.new("Verification expired. Please verify your phone again.", code: "otp_token_invalid", status: :unauthorized)
      end

      record = OtpVerification.find_by(token_jti: decoded[:jti], phone: normalized, purpose: purpose)
      if record.blank? || !record.verified? || record.consumed? || record.verified_at < OtpVerification::TOKEN_TTL.ago
        raise Error.new("Verification expired. Please verify your phone again.", code: "otp_token_invalid", status: :unauthorized)
      end

      record.update!(consumed_at: Time.current)
      record
    end

    private

    def digest(phone, purpose, code)
      secret = Rails.application.secret_key_base
      Digest::SHA256.hexdigest("#{secret}:#{phone}:#{purpose}:#{code}")
    end
  end
end
