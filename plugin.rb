# frozen_string_literal: true

# name: singi-sms-login
# about: TODO
# meta_topic_id: TODO
# version: 0.0.1
# authors: Discourse
# url: TODO
# required_version: 2.7.0

enabled_site_setting :singi_sms_login_enabled

module ::SingiSmsLogin
  PLUGIN_NAME = "singi-sms-login"
end

require_relative "lib/singi_sms_login/engine"

after_initialize do
  # Code which should run after Rails has finished booting
end
