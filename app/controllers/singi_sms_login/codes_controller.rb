# frozen_string_literal: true

module SingiSmsLogin
  class CodesController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :redirect_to_login_if_required, :redirect_to_profile_if_required
    skip_before_action :check_xhr

    before_action :ensure_enabled
    before_action :verify_captcha

    def create
      return render(json: success_json) if params[:honeypot].present?

      phone = PhoneNumber.parse(params[:phone], country_code: params[:country_code])
      enforce_rate_limits!(phone)

      code =
        CodeGenerator.call(phone: phone, ttl: SiteSetting.singi_sms_login_code_ttl_minutes.minutes)
      deliver_code(phone, code)

      log_delivery(phone: phone, status: "success", code: code)
      render json: success_json
    rescue PhoneNumber::InvalidNumber
      log_delivery(
        phone: params[:phone].to_s,
        status: "invalid_phone",
        country_code: params[:country_code],
      )
      render_json_error(I18n.t("singi_sms_login.sign_in.errors.invalid_phone"), status: 422)
    rescue RateLimiter::LimitExceeded
      log_delivery(phone: phone || params[:phone].to_s, status: "rate_limited")
      raise
    rescue SmsProviders::Base::DeliveryError => error
      Rails.logger.warn("singi-sms-login: #{error.message}")
      log_delivery(phone: phone, status: "failed", error_message: error.message)
      render_json_error(I18n.t("singi_sms_login.sign_in.errors.generic"), status: 502)
    end

    private

    def deliver_code(phone, code)
      SmsSender.call(phone: phone, code: code, country: phone.profile)
    rescue SmsProviders::Base::DeliveryError
      raise
    rescue StandardError => error
      raise SmsProviders::Base::DeliveryError, error.message
    end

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

    def log_delivery(phone:, status:, error_message: nil, country_code: nil, code: nil)
      DeliveryLogger.call(
        phone: phone,
        status: status,
        error_message: error_message,
        ip_address: request.remote_ip,
        user_id: current_user&.id,
        country_code: country_code,
        code: code,
      )
    end

    def verify_captcha
      result = CaptchaHelper.verify(params, server_session: server_session, controller: self)
      return if result.pass?

      log_delivery(
        phone: params[:phone].to_s,
        status: "captcha_failed",
        country_code: params[:country_code],
      )
      render_json_error(result.message, status: 422)
    end

    def ensure_enabled
      raise Discourse::NotFound if !SiteSetting.singi_sms_login_enabled
    end
  end
end
