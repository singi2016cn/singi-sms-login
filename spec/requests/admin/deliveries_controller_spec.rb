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

    it "masks phone numbers and does not expose the raw phone" do
      sign_in(admin)

      get "/admin/plugins/singi-sms-login/deliveries.json"

      delivery = response.parsed_body["deliveries"].last
      expect(delivery["masked_phone"]).to eq("+8613*****8000")
      expect(delivery).not_to have_key("phone")
      expect(delivery["ip_address"]).to eq("192.0.2.10")
    end

    it "hides the endpoint from non-admin users" do
      sign_in(user)

      get "/admin/plugins/singi-sms-login/deliveries.json"

      expect(response.status).to eq(404)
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

    it "filters by provider and date range" do
      sign_in(admin)
      old =
        SingiSmsLoginDelivery.create!(
          phone: "+8613900139000",
          country_code: "86",
          provider: "tencent",
          status: "success",
          created_at: 10.days.ago,
          updated_at: 10.days.ago,
        )

      get "/admin/plugins/singi-sms-login/deliveries.json",
          params: {
            provider: "tencent",
            start_date: 11.days.ago.to_date.iso8601,
            end_date: 9.days.ago.to_date.iso8601,
          }

      expect(response.status).to eq(200)
      expect(response.parsed_body["deliveries"].map { |log| log["id"] }).to eq([old.id])
    end

    it "paginates with a cursor" do
      sign_in(admin)
      SingiSmsLoginDelivery.delete_all
      3.times do |index|
        SingiSmsLoginDelivery.create!(
          phone: "+861380013800#{index}",
          country_code: "86",
          provider: "aliyun",
          status: "success",
        )
      end

      get "/admin/plugins/singi-sms-login/deliveries.json", params: { limit: 2 }

      first_page = response.parsed_body
      expect(first_page["deliveries"].length).to eq(2)
      expect(first_page["meta"]["has_more"]).to eq(true)

      get "/admin/plugins/singi-sms-login/deliveries.json",
          params: {
            limit: 2,
            cursor: first_page["meta"]["next_cursor"],
          }

      second_page = response.parsed_body
      expect(second_page["deliveries"].length).to eq(1)
      expect(second_page["meta"]["has_more"]).to eq(false)
      expect(second_page["deliveries"].first["id"]).to be < first_page["deliveries"].last["id"]
    end

    it "rejects an invalid cursor" do
      sign_in(admin)

      get "/admin/plugins/singi-sms-login/deliveries.json", params: { cursor: "not-a-number" }

      expect(response.status).to eq(400)
    end
  end

  describe "#export" do
    it "exports matching logs as CSV with masked phone numbers" do
      sign_in(admin)

      get "/admin/plugins/singi-sms-login/deliveries/export",
          params: {
            provider: "tencent",
          },
          headers: {
            "Accept" => "text/csv",
          }

      expect(response.status).to eq(200)
      expect(response.body).to include("masked_phone")
      expect(response.body).to include("+85291**4567")
      expect(response.body).not_to include("+85291234567")
      expect(response.body).to include("provider timeout")
    end

    it "hides the export from non-admin users" do
      sign_in(user)

      get "/admin/plugins/singi-sms-login/deliveries/export"

      expect(response.status).to eq(404)
    end
  end
end
