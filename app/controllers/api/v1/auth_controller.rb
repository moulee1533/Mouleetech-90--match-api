module Api
  module V1
    class AuthController < ApplicationController
      before_action :authenticate_user!, only: %i[me logout]

      def otp_send
        result = OtpService.send_otp(
          phone: params.require(:phone),
          purpose: params.fetch(:purpose, "register")
        )
        render json: result, status: :ok
      rescue OtpService::Error => e
        render json: { error: e.message, code: e.code }, status: e.status
      end

      def otp_verify
        result = OtpService.verify_otp(
          phone: params.require(:phone),
          purpose: params.fetch(:purpose, "register"),
          code: params.require(:code)
        )
        render json: result, status: :ok
      rescue OtpService::Error => e
        render json: { error: e.message, code: e.code }, status: e.status
      end

      def register
        attrs = register_params.to_h
        phone = User.normalize_phone_value(attrs["phone"] || attrs[:phone])
        attrs["phone"] = phone
        attrs["email"] = "#{phone}@phone.ninetiesmatch.local" if phone.present? && attrs["email"].blank?

        otp_token = params[:otp_token]
        if otp_token.present?
          OtpService.consume_token!(otp_token: otp_token, phone: phone, purpose: "register")
        else
          return render json: { error: "Phone verification is required", code: "otp_token_required" },
                        status: :unauthorized
        end

        user = User.new(attrs.merge(status: "active", signup_step: "basic", profile_completed: false))

        if user.save
          render json: {
            user: UserSerializer.call(user),
            access_token: issue_token(user),
            token_type: "Bearer",
            expires_in: JsonWebToken.expiry_seconds.to_i,
            verification_required: false
          }, status: :created
        else
          render json: { error: "Validation failed", details: user.errors.full_messages },
                 status: :unprocessable_content
        end
      rescue OtpService::Error => e
        render json: { error: e.message, code: e.code }, status: e.status
      end

      def login
        phone = User.normalize_phone_value(params.require(:phone))
        user = User.find_by(phone: phone)

        unless user&.authenticate(params.require(:password))
          return render json: { error: "Invalid phone or password" }, status: :unauthorized
        end

        if user.suspended?
          return render json: { error: "Account suspended" }, status: :forbidden
        end

        render json: token_response(user)
      end

      def password_reset
        phone = User.normalize_phone_value(params.require(:phone))
        otp_token = params.require(:otp_token)
        new_password = params.require(:password)
        confirmation = params[:password_confirmation].presence || new_password

        OtpService.consume_token!(otp_token: otp_token, phone: phone, purpose: "reset_password")

        user = User.find_by(phone: phone)
        return render json: { error: "Account not found" }, status: :not_found if user.blank?

        if user.update(password: new_password, password_confirmation: confirmation)
          user.rotate_jti!
          render json: { message: "Password updated" }, status: :ok
        else
          render json: { error: "Validation failed", details: user.errors.full_messages },
                 status: :unprocessable_content
        end
      rescue OtpService::Error => e
        render json: { error: e.message, code: e.code }, status: e.status
      end

      def me
        render json: { user: UserSerializer.call(current_user, include_profile: true) }
      end

      def logout
        current_user.rotate_jti!
        render json: { message: "Logged out" }
      end

      private

      def register_params
        params.permit(:email, :password, :password_confirmation, :full_name, :phone)
      end
    end
  end
end
