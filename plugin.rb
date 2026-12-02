# frozen_string_literal: true

# name: singi-sms-login
# about: Phone number and SMS verification code login for Discourse
# meta_topic_id: 418719
# version: 1.1.0
# authors: singi
# url: https://github.com/singi2016cn/singi-sms-login
# required_version: 3.5.0

enabled_site_setting :singi_sms_login_enabled

module ::SingiSmsLogin
  PLUGIN_NAME = "singi-sms-login"
end

require_relative "lib/singi_sms_login/engine"
require_relative "lib/singi_sms_login/authenticator"

register_site_setting_area("singi_sms_login")
register_admin_config_login_route("singi_sms_login")

add_admin_route("singi_sms_login.admin.title", "singi-sms-login", use_new_show_route: true)
register_svg_icon "mobile-screen-button"
register_asset "stylesheets/singi-sms-login.scss"
register_asset "stylesheets/admin/singi-sms-login-deliveries.scss", :admin

auth_provider(
  authenticator: SingiSmsLogin::Authenticator.new,
  custom_url: "/singi-sms-login",
  icon: "mobile-screen-button",
  title_setting: "singi_sms_login_button_title",
)
