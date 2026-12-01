# frozen_string_literal: true

module SingiSmsLogin
  class CodeVerifier
    def self.call(phone:, code:, max_attempts:)
      record = SingiSmsLoginCode.for_phone(phone.e164).active.first
      return if record.blank?
      return if !record.verify(code, max_attempts: max_attempts)
      return if !record.consume!

      record
    end
  end
end
