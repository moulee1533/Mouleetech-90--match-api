class MembershipPayment < ApplicationRecord
  belongs_to :user

  STATUSES = %w[created paid failed cancelled].freeze

  validates :plan_code, :currency, presence: true
  validates :amount_paise, numericality: { only_integer: true, greater_than: 0 }
  validates :status, inclusion: { in: STATUSES }

  scope :paid, -> { where(status: "paid") }

  def active_now?
    status == "paid" && (expires_at.nil? || expires_at > Time.current)
  end

  def self.latest_active_for(user_id)
    paid
      .where(user_id: user_id)
      .where("expires_at IS NULL OR expires_at > ?", Time.current)
      .order(activated_at: :desc, created_at: :desc)
      .first
  end
end
