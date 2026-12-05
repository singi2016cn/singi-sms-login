# frozen_string_literal: true

module SingiSmsLogin
  class PowController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :redirect_to_login_if_required, :redirect_to_profile_if_required
    skip_before_action :check_xhr

    def challenge
      mode = SiteSetting.singi_sms_login_captcha_mode
      unless mode.in?(%w[pow_auto pow_only])
        render_json_error("PoW not enabled", status: 404)
        return
      end

      bits = (params[:bits] || SiteSetting.singi_sms_login_pow_bits).to_i
      ttl = SiteSetting.singi_sms_login_pow_ttl_seconds

      challenge = PowCaptcha.issue_challenge(bits: bits, ttl: ttl)
      render json: challenge.as_json
    end
  end
end
