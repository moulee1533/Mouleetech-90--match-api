class SupportTicket < ApplicationRecord
  CATEGORIES = %w[issue feedback suggestion].freeze
  STATUSES = %w[open in_progress resolved closed].freeze

  belongs_to :user

  validates :category, inclusion: { in: CATEGORIES }
  validates :status, inclusion: { in: STATUSES }
  validates :subject, presence: true, length: { maximum: 150 }
  validates :message, presence: true, length: { maximum: 2000 }
end
