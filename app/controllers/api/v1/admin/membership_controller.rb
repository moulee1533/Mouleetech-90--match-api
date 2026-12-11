module Api
  module V1
    module Admin
      class MembershipController < BaseController
        def show_config
          render json: { config: MembershipConfig.current.as_api_json }
        end

        def update_config
          cfg = MembershipConfig.current
          if cfg.update(config_params)
            render json: { config: cfg.as_api_json }
          else
            render json: { error: "Validation failed", details: cfg.errors.full_messages },
                   status: :unprocessable_content
          end
        end

        def payments
          scope = MembershipPayment.includes(:user).order(created_at: :desc)
          scope = scope.where(status: params[:status]) if params[:status].present?

          page = [ params[:page].to_i, 1 ].max
          per_page = params[:per_page].to_i
          per_page = 20 if per_page <= 0
          per_page = [ per_page, 100 ].min

          total = scope.count
          rows = scope.offset((page - 1) * per_page).limit(per_page)

          render json: {
            data: rows.map { |p| serialize_payment(p) },
            meta: { page: page, per_page: per_page, total: total }
          }
        end

        def cancel_payment
          payment = MembershipPayment.includes(:user).find(params[:id])
          payment.update!(status: "cancelled", expires_at: Time.current)
          render json: { payment: serialize_payment(payment), message: "Membership cancelled" }
        end

        private

        def config_params
          params.permit(
            :plan_code,
            :plan_name,
            :price_inr,
            :currency,
            :duration_type,
            :duration_value,
            :duration_label,
            :billing_subtitle,
            :free_invite_limit,
            :free_profile_view_limit,
            :chat_premium_only,
            :popup_title,
            :popup_subtitle,
            :razorpay_key_id
          )
        end

        def serialize_payment(p)
          {
            id: p.id,
            plan_code: p.plan_code,
            amount_paise: p.amount_paise,
            amount_inr: p.amount_paise / 100,
            currency: p.currency,
            razorpay_order_id: p.razorpay_order_id,
            razorpay_payment_id: p.razorpay_payment_id,
            status: p.status,
            activated_at: p.activated_at,
            expires_at: p.expires_at,
            created_at: p.created_at,
            user: {
              id: p.user.id,
              full_name: p.user.full_name,
              phone: p.user.phone
            }
          }
        end
      end
    end
  end
end
