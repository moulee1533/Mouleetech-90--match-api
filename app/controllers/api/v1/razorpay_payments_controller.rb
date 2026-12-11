require "net/http"
require "openssl"
require "json"

module Api
  module V1
    class RazorpayPaymentsController < ApplicationController
      before_action :authenticate_user!

      def create_order
        cfg = MembershipConfig.current
        key_id = cfg.razorpay_key_id.presence || ENV["RAZORPAY_KEY_ID"]
        key_secret = ENV["RAZORPAY_KEY_SECRET"]

        if key_id.blank? || key_secret.blank?
          return render json: {
            error: "Razorpay credentials not configured on server"
          }, status: :service_unavailable
        end

        amount_paise = cfg.amount_paise
        currency = cfg.currency
        receipt = "rcpt_u#{current_user.id}_#{Time.current.to_i}"

        uri = URI("https://api.razorpay.com/v1/orders")
        req = Net::HTTP::Post.new(uri)
        req.basic_auth(key_id, key_secret)
        req["Content-Type"] = "application/json"
        req.body = {
          amount: amount_paise,
          currency: currency,
          receipt: receipt,
          notes: {
            user_id: current_user.id,
            plan_code: cfg.plan_code
          }
        }.to_json

        res = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true) { |http| http.request(req) }
        body = JSON.parse(res.body) rescue {}

        unless res.is_a?(Net::HTTPSuccess) && body["id"].present?
          return render json: {
            error: body.dig("error", "description") || "Failed to create Razorpay order"
          }, status: :bad_gateway
        end

        MembershipPayment.create!(
          user_id: current_user.id,
          plan_code: cfg.plan_code,
          amount_paise: amount_paise,
          currency: currency,
          razorpay_order_id: body["id"],
          status: "created"
        )

        render json: {
          order_id: body["id"],
          key_id: key_id,
          amount: amount_paise,
          currency: currency,
          plan_code: cfg.plan_code
        }, status: :created
      end

      def verify
        payment_id = params[:razorpay_payment_id].to_s.strip
        order_id = params[:razorpay_order_id].to_s.strip.presence
        signature = params[:razorpay_signature].to_s.strip.presence

        if payment_id.blank?
          return render json: { error: "razorpay_payment_id is required" }, status: :unprocessable_content
        end

        key_secret = ENV["RAZORPAY_KEY_SECRET"]
        if key_secret.blank?
          return render json: {
            error: "Razorpay credentials not configured on server"
          }, status: :service_unavailable
        end

        if order_id.blank? || signature.blank?
          return render json: {
            error: "razorpay_order_id and razorpay_signature are required"
          }, status: :unprocessable_content
        end

        expected = OpenSSL::HMAC.hexdigest("SHA256", key_secret, "#{order_id}|#{payment_id}")
        unless ActiveSupport::SecurityUtils.secure_compare(expected, signature)
          return render json: { error: "Invalid Razorpay payment signature" }, status: :unprocessable_content
        end

        cfg = MembershipConfig.current
        now = Time.current
        expires_at = cfg.compute_expires_at(from: now)

        record = MembershipPayment.find_by(user_id: current_user.id, razorpay_order_id: order_id)
        if record.nil?
          return render json: { error: "Unknown order for this user" }, status: :not_found
        end
        if record.status == "paid" && record.razorpay_payment_id == payment_id
          return render json: {
            verified: true,
            is_premium: true,
            plan_code: record.plan_code,
            payment_id: record.razorpay_payment_id,
            activated_at: record.activated_at,
            expires_at: record.expires_at
          }
        end

        record.assign_attributes(
          razorpay_payment_id: payment_id,
          razorpay_signature: signature,
          status: "paid",
          activated_at: now,
          expires_at: expires_at
        )
        record.save!

        render json: {
          verified: true,
          is_premium: true,
          plan_code: record.plan_code,
          payment_id: record.razorpay_payment_id,
          activated_at: record.activated_at,
          expires_at: record.expires_at
        }
      end
    end
  end
end
