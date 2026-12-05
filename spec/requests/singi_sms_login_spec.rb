# frozen_string_literal: true

RSpec.describe SingiSmsLogin::CodesController do
  before do
    SiteSetting.singi_sms_login_provider = "aliyun"
    SiteSetting.singi_sms_login_aliyun_access_key = "key"
    SiteSetting.singi_sms_login_aliyun_access_secret = "secret"
    SiteSetting.singi_sms_login_aliyun_sign_name = "Singi"
    SiteSetting.singi_sms_login_aliyun_template_code = "SMS_1"
    SiteSetting.singi_sms_login_enabled = true
    SiteSetting.singi_sms_login_log_retention = "forever"
    SiteSetting.singi_sms_login_enable_delivery_logging = true
    SiteSetting.singi_sms_login_captcha_mode = "none"
    allow(SingiSmsLogin::SmsSender).to receive(:call).and_return(true)
  end

  after do
    RateLimiter.disable
    RateLimiter.clear_all_global!
  end

  describe "GET /singi-sms-login" do
    it "serves the Ember application shell when enabled" do
      get "/singi-sms-login"

      expect(response.status).to eq(200)
      expect(response.body).to include("data-discourse-setup")
    end

    it "returns not found when the plugin is disabled" do
      SiteSetting.singi_sms_login_enabled = false

      get "/singi-sms-login"

      expect(response.status).to eq(404)
    end
  end

  describe "GET /rucaptcha" do
    it "serves the rucaptcha gem image" do
      get "/rucaptcha"

      expect(response.status).to eq(200)
      expect(response.media_type).to eq("image/jpeg")
    end
  end

  describe "rucaptcha mode" do
    before { SiteSetting.singi_sms_login_captcha_mode = "rucaptcha" }

    it "rejects a code request without an answer" do
      post "/singi-sms-login-api/code", params: { country_code: "86", phone: "13800138000" }

      expect(response.status).to eq(422)
      expect(SingiSmsLoginDelivery.last.status).to eq("captcha_failed")
    end

    it "sends the code when the gem verifies the answer" do
      allow_any_instance_of(SingiSmsLogin::CodesController).to receive(
        :verify_rucaptcha?,
      ).and_return(true)

      post "/singi-sms-login-api/code",
           params: {
             country_code: "86",
             phone: "13800138000",
             rucaptcha_code: "1234",
           }

      expect(response.status).to eq(200)
      expect(SingiSmsLoginDelivery.last.status).to eq("success")
    end
  end

  describe "POST /singi-sms-login-api/code" do
    it "stores a hashed code and sends it" do
      post "/singi-sms-login-api/code", params: { country_code: "86", phone: "13800138000" }

      expect(response.status).to eq(200)
      expect(SingiSmsLoginCode.for_phone("+8613800138000").count).to eq(1)
      expect(SingiSmsLoginDelivery.last.status).to eq("success")
    end

    it "rejects an invalid phone number" do
      post "/singi-sms-login-api/code", params: { country_code: "86", phone: "12345" }

      expect(response.status).to eq(422)
      expect(response.parsed_body["errors"]).to be_present
      expect(SingiSmsLoginDelivery.last.status).to eq("invalid_phone")
    end

    it "rate limits repeat requests" do
      RateLimiter.enable
      params = { country_code: "86", phone: "13800138000" }

      post "/singi-sms-login-api/code", params: params
      post "/singi-sms-login-api/code", params: params

      expect(response.status).to eq(429)
      expect(SingiSmsLoginDelivery.last.status).to eq("rate_limited")
    end

    it "records a failed delivery with the provider error" do
      allow(SingiSmsLogin::SmsSender).to receive(:call).and_raise(
        SingiSmsLogin::SmsProviders::Base::DeliveryError,
        "provider timeout",
      )

      post "/singi-sms-login-api/code", params: { country_code: "86", phone: "13800138000" }

      expect(response.status).to eq(502)
      delivery = SingiSmsLoginDelivery.last
      expect(delivery.status).to eq("failed")
      expect(delivery.error_message).to eq("provider timeout")
      expect(delivery.phone).to eq("+8613800138000")
    end
  end

  describe "POST /singi-sms-login-api/verify" do
    it "consumes the code and returns the OmniAuth callback path" do
      record = SingiSmsLoginCode.generate!(phone: "+8613800138000", ttl: 5.minutes)

      post "/singi-sms-login-api/verify",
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

      post "/singi-sms-login-api/verify",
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

      post "/singi-sms-login-api/verify",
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
