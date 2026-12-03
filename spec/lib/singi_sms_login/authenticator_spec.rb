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

  describe "#after_authenticate" do
    fab!(:user_a) { Fabricate(:user) }
    fab!(:user_b) { Fabricate(:user) }

    let(:phone) { "+8613800138000" }
    let(:auth_hash) do
      OmniAuth::AuthHash.new(
        provider: "singi_sms_login",
        uid: phone,
        info: {
          email: "#{phone.delete("+")}@sms.invalid",
          nickname: "user8000",
          name: nil,
        },
        credentials: {},
        extra: { phone: phone },
      )
    end

    before { SiteSetting.singi_sms_login_allow_connect_existing_user = true }

    context "when the phone has no existing association" do
      it "allows binding to the requesting user" do
        result = authenticator.after_authenticate(auth_hash, existing_account: user_b)

        expect(result.user.id).to eq(user_b.id)
        expect(
          UserAssociatedAccount.find_by(
            provider_name: "singi_sms_login",
            provider_uid: phone,
          ).user_id,
        ).to eq(user_b.id)
      end

      it "creates an unassigned association when no existing_account is given (signup flow)" do
        result = authenticator.after_authenticate(auth_hash)

        expect(result.user).to be_nil
        expect(
          UserAssociatedAccount.find_by(
            provider_name: "singi_sms_login",
            provider_uid: phone,
          ).user,
        ).to be_nil
      end
    end

    context "when the phone is already bound to the requesting user" do
      before do
        UserAssociatedAccount.create!(
          user: user_a,
          provider_name: "singi_sms_login",
          provider_uid: phone,
        )
      end

      it "returns the existing user for a normal login" do
        result = authenticator.after_authenticate(auth_hash)
        expect(result.user.id).to eq(user_a.id)
      end

      it "is idempotent when reconnecting the same user" do
        result = authenticator.after_authenticate(auth_hash, existing_account: user_a)
        expect(result.user.id).to eq(user_a.id)
        expect(
          UserAssociatedAccount.find_by(
            provider_name: "singi_sms_login",
            provider_uid: phone,
          ).user_id,
        ).to eq(user_a.id)
      end
    end

    context "when the phone is already bound to a different user" do
      before do
        UserAssociatedAccount.create!(
          user: user_a,
          provider_name: "singi_sms_login",
          provider_uid: phone,
        )
      end

      it "still allows the owner to log in normally" do
        result = authenticator.after_authenticate(auth_hash)
        expect(result.user.id).to eq(user_a.id)
      end

      it "raises Discourse::InvalidAccess when another user tries to bind it (account takeover protection)" do
        expect {
          authenticator.after_authenticate(auth_hash, existing_account: user_b)
        }.to raise_error(Discourse::InvalidAccess, /already bound/)
      end

      it "does not change the association ownership after a failed reconnect" do
        expect {
          authenticator.after_authenticate(auth_hash, existing_account: user_b)
        }.to raise_error(Discourse::InvalidAccess)

        assoc =
          UserAssociatedAccount.find_by(
            provider_name: "singi_sms_login",
            provider_uid: phone,
          )
        expect(assoc.user_id).to eq(user_a.id)
        expect {
          authenticator.after_authenticate(auth_hash, existing_account: user_b)
        }.to raise_error(Discourse::InvalidAccess)
      end
    end
  end
end
