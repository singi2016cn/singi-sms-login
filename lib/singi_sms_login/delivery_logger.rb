# frozen_string_literal: true

require_relative "country_registry"

module SingiSmsLogin
  class DeliveryLogger
    def self.call(phone:, status:, error_message: nil, ip_address: nil, user_id: nil)
      phone_value = phone.respond_to?(:e164) ? phone.e164 : phone.to_s
      country_code =
        if phone.respond_to?(:country_code)
          phone.country_code
        else
          SingiSmsLogin::CountryRegistry.default_code
        end

      SingiSmsLoginDelivery.create!(
        phone: phone_value,
        country_code: country_code,
        provider: SiteSetting.singi_sms_login_provider,
        status: status,
        error_message: error_message,
        ip_address: ip_address,
        user_id: user_id,
      )
    end
  end
end
