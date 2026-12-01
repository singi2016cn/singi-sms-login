# frozen_string_literal: true

module SingiSmsLogin
  class CodeGenerator
    def self.call(phone:, ttl:)
      SingiSmsLoginCode.generate!(phone: phone.e164, ttl: ttl).code
    end
  end
end
