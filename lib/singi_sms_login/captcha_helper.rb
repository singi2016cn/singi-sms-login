# frozen_string_literal: true

module SingiSmsLogin
  module CaptchaHelper
    class Result
      attr_reader :pass, :message, :mode

      def initialize(pass:, message: nil, mode: nil)
        @pass = pass
        @message = message
        @mode = mode
      end

      def pass? = @pass
    end

    DISCOURSE_CAPTCHA_PROVIDERS = {
      "hcaptcha" => [
        "DiscourseCaptcha::HcaptchaProvider",
        %i[hcaptcha_site_key hcaptcha_secret_key],
      ],
      "recaptcha_v2" => [
        "DiscourseCaptcha::RecaptchaProvider",
        %i[recaptcha_v2_site_key recaptcha_v2_secret_key],
      ],
      "recaptcha_v3" => [
        "DiscourseCaptcha::RecaptchaV3Provider",
        %i[recaptcha_v3_site_key recaptcha_v3_secret_key],
      ],
    }.freeze

    def self.verify(params = {}, server_session: nil, controller: nil, **keyword_params)
      params = params.merge(keyword_params) if keyword_params.present?
      mode = SiteSetting.singi_sms_login_captcha_mode
      fallback = SiteSetting.singi_sms_login_captcha_fallback

      return Result.new(pass: true, mode: "none") if mode == "none"

      if mode.in?(%w[pow_auto pow_only])
        if params[:pow_prefix].present? && params[:pow_nonce].present?
          result = PowCaptcha.verify(params[:pow_prefix], params[:pow_nonce])
          return Result.new(pass: true, mode: "pow") if result.valid?

          if mode == "pow_auto"
            downgraded =
              try_fallback(
                fallback,
                params: params,
                server_session: server_session,
                controller: controller,
              )
            return downgraded if downgraded
          end

          return(
            Result.new(
              pass: false,
              message: I18n.t("singi_sms_login.errors.pow_invalid"),
              mode: "pow",
            )
          )
        end

        if mode == "pow_only"
          return(
            Result.new(
              pass: false,
              message: I18n.t("singi_sms_login.errors.pow_invalid"),
              mode: "pow",
            )
          )
        end

        downgraded =
          try_fallback(
            fallback,
            params: params,
            server_session: server_session,
            controller: controller,
          )
        return downgraded if downgraded
      end

      return verify_rucaptcha(params, controller: controller) if mode == "rucaptcha"

      return verify_discourse_captcha(server_session: server_session) if mode == "discourse_captcha"

      Result.new(pass: false, message: I18n.t("singi_sms_login.errors.captcha_unavailable"))
    end

    def self.try_fallback(fallback, params:, server_session:, controller:)
      case fallback
      when "rucaptcha"
        verify_rucaptcha_with_check(params, controller: controller)
      when "discourse"
        verify_discourse_captcha_with_check(server_session: server_session)
      when "auto"
        if discourse_captcha_enabled?
          verify_discourse_captcha_with_check(server_session: server_session)
        else
          verify_rucaptcha_with_check(params, controller: controller)
        end
      end
    end

    def self.verify_rucaptcha(params, controller:)
      answer = params[:rucaptcha_code]
      return invalid_result("rucaptcha_invalid", "rucaptcha") if answer.blank?
      return unavailable_result("rucaptcha") unless rucaptcha_helper_available?(controller)

      passed = controller.send(:verify_rucaptcha?, nil, captcha: answer)
      if passed
        Result.new(pass: true, mode: "rucaptcha")
      else
        invalid_result("rucaptcha_invalid", "rucaptcha")
      end
    rescue StandardError => error
      Rails.logger.warn(
        "singi-sms-login: rucaptcha verification failed: #{error.class} - #{error.message}",
      )
      invalid_result("rucaptcha_invalid", "rucaptcha")
    end

    def self.verify_rucaptcha_with_check(params, controller:)
      return nil if params[:rucaptcha_code].blank?
      return nil unless rucaptcha_helper_available?(controller)
      verify_rucaptcha(params, controller: controller)
    end

    def self.rucaptcha_helper_available?(controller)
      defined?(RuCaptcha) && controller.respond_to?(:verify_rucaptcha?, true)
    end

    def self.verify_discourse_captcha(server_session:)
      provider = discourse_captcha_provider
      return unavailable_result("discourse") if provider.nil? || server_session.nil?

      token = provider.fetch_captcha_token(server_session)
      return invalid_result("captcha_invalid", "discourse") if token.blank?

      provider.validate_captcha_response(provider.send_captcha_verification(token))
      Result.new(pass: true, mode: "discourse")
    rescue StandardError => error
      Rails.logger.warn(
        "singi-sms-login: captcha verification failed: #{error.class} - #{error.message}",
      )
      invalid_result("captcha_invalid", "discourse")
    end

    def self.verify_discourse_captcha_with_check(server_session:)
      return nil unless discourse_captcha_enabled?
      verify_discourse_captcha(server_session: server_session)
    end

    def self.discourse_captcha_enabled?
      !discourse_captcha_provider.nil?
    end

    def self.discourse_captcha_provider
      return nil unless defined?(::DiscourseCaptcha::CaptchaProvider)
      return nil unless SiteSetting.respond_to?(:discourse_captcha_enabled)
      return nil unless SiteSetting.discourse_captcha_enabled
      return nil unless SiteSetting.respond_to?(:discourse_captcha_provider)

      provider = SiteSetting.discourse_captcha_provider
      return nil if provider.blank? || provider == ::DiscourseCaptcha::CaptchaProvider::NONE

      spec = DISCOURSE_CAPTCHA_PROVIDERS[provider]
      return nil if spec.blank?

      klass = spec[0].safe_constantize
      return nil if klass.nil?
      unless spec[1].all? { |key|
               SiteSetting.respond_to?(key) && SiteSetting.public_send(key).present?
             }
        return nil
      end

      klass.new
    end

    def self.unavailable_result(mode)
      Result.new(
        pass: false,
        message: I18n.t("singi_sms_login.errors.captcha_unavailable"),
        mode: mode,
      )
    end

    def self.invalid_result(key, mode)
      Result.new(pass: false, message: I18n.t("singi_sms_login.errors.#{key}"), mode: mode)
    end
  end
end
