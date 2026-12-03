# frozen_string_literal: true

RSpec.describe SingiSmsLogin::Authenticator do
  subject(:authenticator) { described_class.new }

  before do
    SiteSetting.singi_sms_login_provider = "aliyun"
    SiteSetting.singi_sms_login_aliyun_access_key = "key"
    SiteSetting.singi_sms_login_aliyun_access_secret = "secret"
    SiteSetting.singi_sms_login_aliyun_sign_name = "Singi"
    SiteSetting.singi_sms_login_aliyun_template_code = "SMS_1"
  end

  describe "configuration" do
    it "is enabled only when the provider credentials are present" do
      SiteSetting.singi_sms_login_enabled = true

      expect(authenticator.name).to eq("singi_sms_login")
      expect(authenticator).to be_enabled

      SiteSetting.singi_sms_login_aliyun_template_code = ""
      expect(authenticator).not_to be_configured
    end

    it "requires Tencent settings when Tencent is selected" do
      SiteSetting.singi_sms_login_provider = "tencent"

      expect(authenticator.required_settings).to include(
        :singi_sms_login_tencent_sdk_app_id,
        :singi_sms_login_tencent_secret_id,
        :singi_sms_login_tencent_secret_key,
      )
    end

    it "requires no credentials for the test provider" do
      SiteSetting.singi_sms_login_provider = "test"

      expect(authenticator.required_settings).to eq([])
      expect(authenticator).to be_configured
    end
  end

  describe "account matching" do
    it "trusts the verified phone number and matches by email only" do
      expect(authenticator.primary_email_verified?(nil)).to eq(true)
      expect(authenticator.match_by_email).to eq(true)
      expect(authenticator.match_by_username).to eq(false)
    end
  end

  describe "#description_for_user" do
    it "shows a masked phone number" do
      user = Fabricate(:user)
      UserAssociatedAccount.create!(
        user: user,
        provider_name: "singi_sms_login",
        provider_uid: "+8613800138000",
      )

      expect(authenticator.description_for_user(user)).to eq("+8613*****8000")
    end
  end
end
