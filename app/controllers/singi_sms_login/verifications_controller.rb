# frozen_string_literal: true

module SingiSmsLogin
  class VerificationsController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :redirect_to_login_if_required, :redirect_to_profile_if_required
    skip_before_action :check_xhr

    before_action :ensure_enabled

    def create
      phone = PhoneNumber.parse(params[:phone], country_code: params[:country_code])
      RateLimiter.new(nil, "singi_sms_login_verify_ip:#{request.remote_ip}", 30, 1.hour).performed!

      verified =
        CodeVerifier.call(
          phone: phone,
          code: params[:code],
          max_attempts: SiteSetting.singi_sms_login_max_attempts,
        )
      if verified.blank?
        return render_json_error(I18n.t("singi_sms_login.sign_in.errors.invalid_code"), status: 422)
      end

      ProofManager.issue(request.server_session, phone: phone.e164)

      render json: success_json.merge(redirect: "/auth/singi_sms_login/callback")
    rescue PhoneNumber::InvalidNumber
      render_json_error(I18n.t("singi_sms_login.sign_in.errors.invalid_phone"), status: 422)
    end

    private

    def ensure_enabled
      raise Discourse::NotFound if !SiteSetting.singi_sms_login_enabled
    end
  end
end
