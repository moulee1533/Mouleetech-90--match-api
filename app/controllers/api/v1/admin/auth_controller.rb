module Api
  module V1
    module Admin
      class AuthController < ApplicationController
        include StaffAuthenticable

        def login
          username = params.require(:username).to_s.strip.downcase
          password = params.require(:password)

          staff = StaffUser.find_by(username: username)

          unless staff&.authenticate(password)
            return render json: { error: "Invalid username or password" }, status: :unauthorized
          end

          unless staff.active?
            return render json: { error: "Account inactive" }, status: :forbidden
          end

          render json: staff_token_response(staff)
        end

        def me
          authenticate_staff!
          return if performed?

          render json: { staff: StaffUserSerializer.call(current_staff) }
        end

        def logout
          authenticate_staff!
          return if performed?

          current_staff.rotate_jti!
          render json: { message: "Logged out" }
        end

        def change_password
          authenticate_staff!
          return if performed?

          current_password = params[:current_password].to_s
          new_password = params[:new_password].to_s
          confirmation = params[:new_password_confirmation].to_s

          unless current_staff.authenticate(current_password)
            return render json: { error: "Current password is incorrect" }, status: :unprocessable_content
          end

          if new_password.length < 8
            return render json: { error: "New password must be at least 8 characters" }, status: :unprocessable_content
          end

          if new_password != confirmation
            return render json: { error: "New password and confirmation do not match" }, status: :unprocessable_content
          end

          if current_staff.update(password: new_password, password_confirmation: confirmation)
            render json: { message: "Password updated successfully" }
          else
            render json: { error: current_staff.errors.full_messages.join(", ") }, status: :unprocessable_content
          end
        end
      end
    end
  end
end
