# frozen_string_literal: true

require_relative "omniauth_strategy"

module SingiSmsLogin
  class Authenticator < Auth::ManagedAuthenticator
    def name
      "singi_sms_login"
    end

    def display_name
      SiteSetting.singi_sms_login_button_title.presence || "Phone"
    end

    def enable_setting
      :singi_sms_login_enabled
    end

    def required_settings
      case SiteSetting.singi_sms_login_provider
      when "test"
        []
      when "tencent"
        %i[
          singi_sms_login_tencent_sdk_app_id
          singi_sms_login_tencent_secret_id
          singi_sms_login_tencent_secret_key
          singi_sms_login_tencent_sign_name
          singi_sms_login_tencent_template_id
        ]
      else
        %i[
          singi_sms_login_aliyun_access_key
          singi_sms_login_aliyun_access_secret
          singi_sms_login_aliyun_sign_name
          singi_sms_login_aliyun_template_code
        ]
      end
    end

    def register_middleware(omniauth)
      omniauth.provider SingiSmsLogin::OmniAuthStrategy,
                        name: "singi_sms_login",
                        setup:
                          lambda { |env|
                            opts = env["omniauth.strategy"].options
                            opts.email_domain = PhoneNumber::VIRTUAL_EMAIL_DOMAIN
                          }
    end

    def primary_email_verified?(_auth_token)
      true
    end

    def match_by_email
      true
    end

    def match_by_username
      false
    end

    def can_revoke?
      true
    end

    def can_connect_existing_user?
      SiteSetting.singi_sms_login_allow_connect_existing_user
    end

    def description_for_user(user)
      association = UserAssociatedAccount.find_by(provider_name: name, user_id: user.id)
      return "" if association.blank?

      mask_phone(association.provider_uid)
    end

    def description_for_auth_hash(auth_token)
      phone = auth_token.dig(:extra, :phone)
      phone.present? ? mask_phone(phone) : ""
    end

    def revoke(user, skip_remote: false)
      association = UserAssociatedAccount.find_by(provider_name: name, user_id: user.id)
      raise Discourse::NotFound if association.blank?

      association.destroy!
      true
    end

    def after_authenticate(auth_token, existing_account: nil)
      association =
        UserAssociatedAccount.find_by(
          provider_name: auth_token[:provider],
          provider_uid: auth_token[:uid],
        )

      if existing_account && association && association.user_id != existing_account.id
        raise Discourse::InvalidAccess.new(
                I18n.t(
                  "singi_sms_login.connect.already_bound",
                  phone: description_for_auth_hash(auth_token),
                ),
              )
      end

      super
    end

    private

    def mask_phone(phone)
      PhoneNumber.from_e164(phone).masked
    rescue PhoneNumber::InvalidNumber
      phone.to_s
    end
  end
end
