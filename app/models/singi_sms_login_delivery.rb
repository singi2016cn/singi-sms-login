# frozen_string_literal: true

class SingiSmsLoginDelivery < ActiveRecord::Base
  STATUSES = %w[success failed rate_limited invalid_phone].freeze
  PROVIDERS = %w[aliyun tencent test].freeze

  RETENTION_DAYS = {
    "one_month" => 30,
    "three_months" => 90,
    "six_months" => 180,
    "one_year" => 365,
  }.freeze

  validates :phone, :country_code, :provider, :status, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :provider, inclusion: { in: PROVIDERS }

  scope :with_phone,
        ->(phone) { where("phone ILIKE ?", "%#{sanitize_sql_like(phone.to_s)}%") if phone.present? }
  scope :with_status, ->(status) { where(status: status) if STATUSES.include?(status) }
  scope :with_provider, ->(provider) { where(provider: provider) if PROVIDERS.include?(provider) }
  scope :created_from, ->(time) { where("created_at >= ?", time) if time }
  scope :created_until, ->(time) { where("created_at <= ?", time) if time }
  scope :recent_first, -> { order(id: :desc) }

  def self.retention_days
    setting = SiteSetting.singi_sms_login_log_retention
    return nil if setting == "forever"
    return SiteSetting.singi_sms_login_log_retention_days if setting == "custom"

    RETENTION_DAYS[setting]
  end

  def self.prune_old!
    days = retention_days.to_i
    return if days <= 0

    where("created_at < ?", days.days.ago).delete_all
  end

  def masked_phone
    return phone if provider == "test"

    SingiSmsLogin::PhoneNumber.parse(phone).masked
  rescue SingiSmsLogin::PhoneNumber::InvalidNumber
    self.class.mask_raw_phone(phone)
  end

  def display_code
    return code if provider == "test"
  end

  def self.mask_raw_phone(value)
    digits = value.to_s.delete("^0-9")
    return "***" if digits.blank?
    return "+#{digits.first(2)}***" if digits.length <= 6

    "+#{digits.first(2)}#{"*" * (digits.length - 6)}#{digits.last(4)}"
  end
end