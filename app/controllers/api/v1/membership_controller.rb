module Api
  module V1
    class MembershipController < ApplicationController
      before_action :authenticate_user!, only: %i[show_status]

      def show_config
        render json: { config: MembershipConfig.current.as_api_json }
      end

      def show_status
        payment = MembershipPayment.latest_active_for(current_user.id)
        if payment
          render json: {
            is_premium: true,
            active: true,
            plan_code: payment.plan_code,
            payment_id: payment.razorpay_payment_id,
            activated_at: payment.activated_at,
            expires_at: payment.expires_at
          }
        else
          render json: {
            is_premium: false,
            active: false,
            plan_code: nil,
            payment_id: nil,
            activated_at: nil,
            expires_at: nil
          }
        end
      end
    end
  end
end
