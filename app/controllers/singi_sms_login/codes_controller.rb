# frozen_string_literal: true

module SingiSmsLogin
  class CodesController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :redirect_to_login_if_required, :redirect_to_profile_if_required
    skip_before_action :check_xhr

    before_action :ensure_enabled

    def create
      return render(json: success_json) if params[:honeypot].present?

      phone = PhoneNumber.parse(params[:phone], country_code: params[:country_code])
      enforce_rate_limits!(phone)

      code =
        CodeGenerator.call(phone: phone, ttl: SiteSetting.singi_sms_login_code_ttl_minutes.minutes)
      SmsSender.call(phone: phone, code: code, country: phone.profile)

      render json: success_json
    rescue PhoneNumber::InvalidNumber
      render_json_error(I18n.t("singi_sms_login.sign_in.errors.invalid_phone"), status: 422)
    rescue SmsProviders::Base::DeliveryError => error
      Rails.logger.warn("singi-sms-login: #{error.message}")
      render_json_error(I18n.t("singi_sms_login.sign_in.errors.generic"), status: 502)
    end

    private

    def enforce_rate_limits!(phone)
      RateLimiter.new(
        nil,
        "singi_sms_login_phone:#{phone.e164}",
        1,
        SiteSetting.singi_sms_login_resend_seconds,
      ).performed!
      RateLimiter.new(nil, "singi_sms_login_ip:#{request.remote_ip}", 10, 1.hour).performed!
      RateLimiter.new(nil, "singi_sms_login_global", 100, 1.hour, global: true).performed!
    end

    def ensure_enabled
      raise Discourse::NotFound if !SiteSetting.singi_sms_login_enabled
    end
  end
end
