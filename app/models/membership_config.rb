class MembershipConfig < ApplicationRecord
  DURATION_TYPES = %w[lifetime months days].freeze

  validates :plan_code, :plan_name, :currency, :duration_label, :popup_title, presence: true
  validates :price_inr, numericality: { only_integer: true, greater_than: 0 }
  validates :free_invite_limit, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :free_profile_view_limit, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :duration_type, inclusion: { in: DURATION_TYPES }

  def self.current
    first || create!
  end

  def amount_paise
    price_inr * 100
  end

  def compute_expires_at(from: Time.current)
    case duration_type
    when "months"
      months = duration_value.to_i
      months.positive? ? from + months.months : nil
    when "days"
      days = duration_value.to_i
      days.positive? ? from + days.days : nil
    else
      nil
    end
  end

  def as_api_json
    {
      id: id,
      plan_code: plan_code,
      plan_name: plan_name,
      price_inr: price_inr,
      currency: currency,
      duration_type: duration_type,
      duration_value: duration_value,
      duration_label: duration_label,
      billing_subtitle: billing_subtitle,
      free_invite_limit: free_invite_limit,
      free_profile_view_limit: free_profile_view_limit,
      chat_premium_only: chat_premium_only,
      popup_title: popup_title,
      popup_subtitle: popup_subtitle,
      razorpay_key_id: razorpay_key_id.presence || ENV["RAZORPAY_KEY_ID"],
      updated_at: updated_at
    }
  end
end
