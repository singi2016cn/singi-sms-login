# frozen_string_literal: true

module SingiSmsLogin
  class SmsSender
    class UnknownProvider < StandardError
    end

    PROVIDERS = {
      "aliyun" => SmsProviders::Aliyun,
      "tencent" => SmsProviders::Tencent,
      "test" => SmsProviders::Test,
    }.freeze

    def self.call(phone:, code:, country: :default)
      provider_class = PROVIDERS[SiteSetting.singi_sms_login_provider]
      if provider_class.blank?
        raise UnknownProvider, "Unknown SMS provider: #{SiteSetting.singi_sms_login_provider}"
      end

      provider_class.new.send_code(phone: phone, code: code, country: country)
    end
  end
end
