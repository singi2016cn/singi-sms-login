# frozen_string_literal: true

class SingiSmsLoginDelivery < ActiveRecord::Base
  STATUSES = %w[success failed rate_limited invalid_phone].freeze
  PROVIDERS = %w[aliyun tencent].freeze

  RETENTION_DAYS = {
    "one_month" => 30,
    "three_months" => 90,
    "six_months" => 180,
    "one_year" => 365,
  }.freeze

  validates :phone, :country_code, :provider, :status, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :provider, inclusion: { in: PROVIDERS }

  after_create :prune_old_records

  scope :with_phone,
        ->(phone) { where("phone ILIKE ?", "%#{sanitize_sql_like(phone.to_s)}%") if phone.present? }
  scope :with_status, ->(status) { where(status: status) if status.present? }
  scope :with_provider, ->(provider) { where(provider: provider) if provider.present? }
  scope :recent_first, -> { order(id: :desc) }

  def self.retention_days
    setting = SiteSetting.singi_sms_login_log_retention
    return nil if setting == "forever"
    return SiteSetting.singi_sms_login_log_retention_days if setting == "custom"

    RETENTION_DAYS[setting]
  end

  def self.prune_old!
    days = retention_days
    return if days.blank?

    where("created_at < ?", days.days.ago).delete_all
  end

  private

  def prune_old_records
    self.class.prune_old!
  end
end
