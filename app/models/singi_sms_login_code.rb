# frozen_string_literal: true

class SingiSmsLoginCode < ActiveRecord::Base
  class CodeAccessError < StandardError
  end

  CODE_LENGTH = 6

  validates :phone, :code_hash, :expires_at, presence: true

  scope :for_phone, ->(phone) { where(phone: phone) }
  scope :active, -> { where(consumed_at: nil).where("expires_at > ?", Time.zone.now) }

  def self.generate!(phone:, ttl:)
    code = SecureRandom.random_number(10**CODE_LENGTH).to_s.rjust(CODE_LENGTH, "0")

    record =
      transaction do
        for_phone(phone).delete_all
        create!(phone: phone, code_hash: hash_code(code), expires_at: ttl.from_now)
      end

    record.instance_variable_set(:@code, code)
    record
  end

  def self.hash_code(code)
    OpenSSL::HMAC.hexdigest("SHA256", GlobalSetting.safe_secret_key_base, code)
  end

  def code
    raise CodeAccessError if @code.blank?

    @code
  end

  def verify(submitted, max_attempts:)
    return false if consumed_at.present? || expires_at <= Time.zone.now

    attempts_count = DB.query_single(<<~SQL, id: id, max: max_attempts).first
        UPDATE singi_sms_login_codes
        SET attempts = attempts + 1
        WHERE id = :id AND attempts < :max
        RETURNING attempts
      SQL
    return false if attempts_count.nil?

    self.attempts = attempts_count

    if ActiveSupport::SecurityUtils.secure_compare(code_hash, self.class.hash_code(submitted.to_s))
      update_columns(attempts: 0)
      true
    else
      false
    end
  end

  def consume!
    now = Time.zone.now
    won = self.class.where(id: id, consumed_at: nil).update_all(consumed_at: now) == 1
    self.consumed_at = now if won
    won
  end
end
