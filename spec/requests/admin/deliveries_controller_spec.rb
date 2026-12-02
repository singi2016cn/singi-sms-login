# frozen_string_literal: true

RSpec.describe SingiSmsLogin::Admin::DeliveriesController do
  fab!(:admin)
  fab!(:user)

  before do
    SiteSetting.singi_sms_login_provider = "aliyun"
    SiteSetting.singi_sms_login_aliyun_access_key = "key"
    SiteSetting.singi_sms_login_aliyun_access_secret = "secret"
    SiteSetting.singi_sms_login_aliyun_sign_name = "Singi"
    SiteSetting.singi_sms_login_aliyun_template_code = "SMS_1"
    SiteSetting.singi_sms_login_enabled = true
    SiteSetting.singi_sms_login_log_retention = "forever"
    SingiSmsLoginDelivery.create!(
      phone: "+8613800138000",
      country_code: "86",
      provider: "aliyun",
      status: "success",
      ip_address: "192.0.2.10",
      user_id: user.id,
    )
    SingiSmsLoginDelivery.create!(
      phone: "+85291234567",
      country_code: "852",
      provider: "tencent",
      status: "failed",
      error_message: "provider timeout",
      ip_address: "192.0.2.11",
    )
  end

  describe "#index" do
    it "returns delivery logs to admins" do
      sign_in(admin)

      get "/admin/plugins/singi-sms-login/deliveries.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["deliveries"].length).to eq(2)
    end

    it "denies non-admin users" do
      sign_in(user)

      get "/admin/plugins/singi-sms-login/deliveries.json"

      expect(response.status).to eq(403)
    end

    it "filters by phone and status" do
      sign_in(admin)

      get "/admin/plugins/singi-sms-login/deliveries.json",
          params: {
            phone: "91234567",
            status: "failed",
          }

      expect(response.status).to eq(200)
      expect(response.parsed_body["deliveries"].length).to eq(1)
      expect(response.parsed_body["deliveries"].first["status"]).to eq("failed")
    end
  end

  describe "#export" do
    it "exports all matching logs as CSV" do
      sign_in(admin)
      post "/singi-sms-login-api/admin/deliveries/export",
           params: {
             provider: "tencent",
           },
           headers: {
             "Accept" => "text/csv",
           }

      expect(response.status).to eq(200)
      expect(response.body).to include("phone")
      expect(response.body).to include("+85291234567")
      expect(response.body).to include("provider timeout")
    end
  end
end
