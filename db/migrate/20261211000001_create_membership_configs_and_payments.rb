class CreateMembershipConfigsAndPayments < ActiveRecord::Migration[8.1]
  def change
    create_table :membership_configs do |t|
      t.string  :plan_code, null: false, default: "lifetime_gold"
      t.string  :plan_name, null: false, default: "90's Match Gold"
      t.integer :price_inr, null: false, default: 699
      t.string  :currency, null: false, default: "INR"
      t.string  :duration_type, null: false, default: "lifetime"
      t.integer :duration_value
      t.string  :duration_label, null: false, default: "Lifetime"
      t.string  :billing_subtitle, null: false, default: "One-time payment · No renewal"
      t.integer :free_invite_limit, null: false, default: 3
      t.integer :free_profile_view_limit, null: false, default: 10
      t.boolean :chat_premium_only, null: false, default: true
      t.string  :popup_title, null: false, default: "Free vs. Premium Access"
      t.string  :popup_subtitle, null: false, default: "Pay ₹699 once and unlock everything for life."
      t.string  :razorpay_key_id

      t.timestamps
    end

    create_table :membership_payments do |t|
      t.references :user, null: false, foreign_key: true
      t.string  :plan_code, null: false
      t.integer :amount_paise, null: false
      t.string  :currency, null: false, default: "INR"
      t.string  :razorpay_order_id
      t.string  :razorpay_payment_id
      t.string  :razorpay_signature
      t.string  :status, null: false, default: "created"
      t.datetime :activated_at
      t.datetime :expires_at

      t.timestamps
    end

    add_index :membership_payments, :razorpay_order_id
    add_index :membership_payments, :razorpay_payment_id
    add_index :membership_payments, [ :user_id, :status ]
  end
end
