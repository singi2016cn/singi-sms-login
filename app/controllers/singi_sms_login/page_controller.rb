# frozen_string_literal: true

module SingiSmsLogin
  class PageController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :redirect_to_login_if_required, :redirect_to_profile_if_required
    skip_before_action :check_xhr

    def show
      raise Discourse::NotFound if !SiteSetting.singi_sms_login_enabled

      render "default/empty"
    end
  end
end
