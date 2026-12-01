# frozen_string_literal: true

RSpec.describe SingiSmsLogin::SignInController do
  before do
    SiteSetting.singi_sms_login_provider = "aliyun"
    SiteSetting.singi_sms_login_aliyun_access_key = "key"
    SiteSetting.singi_sms_login_aliyun_access_secret = "secret"
    SiteSetting.singi_sms_login_aliyun_sign_name = "Singi"
    SiteSetting.singi_sms_login_aliyun_template_code = "SMS_1"
    SiteSetting.singi_sms_login_enabled = true
    allow(SingiSmsLogin::SmsSender).to receive(:call).and_return(true)
  end

  after do
    RateLimiter.disable
    RateLimiter.clear_all_global!
  end

  describe "#show" do
    it "renders the phone login page with supported country codes" do
      get "/singi-sms-login"

      expect(response.status).to eq(200)
      expect(response.body).to include("+86")
      expect(response.body).to include("+852")
      expect(response.body).to include("+853")
    end

    it "returns not found when the plugin is disabled" do
      SiteSetting.singi_sms_login_enabled = false

      get "/singi-sms-login"

      expect(response.status).to eq(404)
    end
  end

  describe "POST /singi-sms-login/code" do
    it "stores a hashed code and sends it" do
      post "/singi-sms-login/code", params: { country_code: "86", phone: "13800138000" }

      expect(response.status).to eq(200)
      expect(SingiSmsLoginCode.for_phone("+8613800138000").count).to eq(1)
    end

    it "rejects an invalid phone number" do
      post "/singi-sms-login/code", params: { country_code: "86", phone: "12345" }

      expect(response.status).to eq(422)
      expect(response.parsed_body["errors"]).to be_present
    end

    it "rate limits repeat requests" do
      RateLimiter.enable
      params = { country_code: "86", phone: "13800138000" }

      post "/singi-sms-login/code", params: params
      post "/singi-sms-login/code", params: params

      expect(response.status).to eq(429)
    end
  end

  describe "POST /singi-sms-login/verify" do
    it "consumes the code and returns the OmniAuth callback path" do
      record = SingiSmsLoginCode.generate!(phone: "+8613800138000", ttl: 5.minutes)

      post "/singi-sms-login/verify",
           params: {
             country_code: "86",
             phone: "13800138000",
             code: record.code,
           }

      expect(response.status).to eq(200)
      expect(response.parsed_body["redirect"]).to eq("/auth/singi_sms_login/callback")
      expect(record.reload.consumed_at).to be_present
    end

    it "rejects a wrong code" do
      SingiSmsLoginCode.generate!(phone: "+8613800138000", ttl: 5.minutes)

      post "/singi-sms-login/verify",
           params: {
             country_code: "86",
             phone: "13800138000",
             code: "999999",
           }

      expect(response.status).to eq(422)
    end
  end

  describe "GET /auth/singi_sms_login/callback" do
    it "accepts a proof issued by verification" do
      record = SingiSmsLoginCode.generate!(phone: "+8613800138000", ttl: 5.minutes)

      post "/singi-sms-login/verify",
           params: {
             country_code: "86",
             phone: "13800138000",
             code: record.code,
           }

      get "/auth/singi_sms_login/callback"

      expect(response.status).to eq(302)
    end

    it "fails without a proof" do
      get "/auth/singi_sms_login/callback"

      expect(response.status).to eq(302)
      expect(response.location).to include("/auth/failure")
    end
  end
end
