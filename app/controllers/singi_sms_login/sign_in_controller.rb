# frozen_string_literal: true

module SingiSmsLogin
  class SignInController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    layout "no_ember"

    skip_before_action :redirect_to_login_if_required, :redirect_to_profile_if_required
    skip_before_action :check_xhr

    before_action :ensure_enabled

    def show
      @countries = CountryRegistry.all
      @resend_seconds = SiteSetting.singi_sms_login_resend_seconds
      @default_country_code = CountryRegistry.default_code
    end

    private

    def ensure_enabled
      raise Discourse::NotFound if !SiteSetting.singi_sms_login_enabled
    end
  end
end
