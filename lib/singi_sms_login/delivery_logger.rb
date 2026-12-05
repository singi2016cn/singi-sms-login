# frozen_string_literal: true

require_relative "country_registry"

module SingiSmsLogin
  class DeliveryLogger
    MAX_PHONE_LENGTH = 64

    def self.call(
      phone:,
      status:,
      error_message: nil,
      ip_address: nil,
      user_id: nil,
      country_code: nil,
      code: nil
    )
      return unless SiteSetting.singi_sms_login_enable_delivery_logging

      phone_value = phone.respond_to?(:e164) ? phone.e164 : phone.to_s
      phone_value = phone_value.first(MAX_PHONE_LENGTH)
      phone_value = "unknown" if phone_value.blank?

      country_code =
        if phone.respond_to?(:country_code)
          phone.country_code
        else
          sanitized = country_code.to_s.delete("^0-9")
          sanitized.presence || SingiSmsLogin::CountryRegistry.default_code
        end

      SingiSmsLoginDelivery.create!(
        phone: phone_value,
        country_code: country_code,
        provider: SiteSetting.singi_sms_login_provider,
        status: status,
        error_message: error_message,
        ip_address: ip_address,
        user_id: user_id,
        code: code,
      )
    rescue StandardError => error
      Rails.logger.warn(
        "singi-sms-login: failed to record delivery (#{error.class}): #{error.message}",
      )
      nil
    end
  end
end
