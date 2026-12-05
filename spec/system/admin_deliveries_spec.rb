# frozen_string_literal: true

RSpec.describe "Admin delivery logs" do
  fab!(:admin)

  before do
    enable_current_plugin
    SiteSetting.singi_sms_login_provider = "test"
    sign_in(admin)
  end

  it "lists delivery logs on the admin page" do
    SingiSmsLoginDelivery.create!(
      phone: "+8613800138000",
      country_code: "86",
      provider: "test",
      status: "success",
      ip_address: "192.0.2.10",
      code: "123456",
    )
    SingiSmsLoginDelivery.create!(
      phone: "+85291234567",
      country_code: "852",
      provider: "aliyun",
      status: "failed",
      error_message: "SMS gateway timeout",
      ip_address: "192.0.2.11",
    )

    visit("/admin/plugins/singi-sms-login/deliveries")

    expect(page).to have_text(I18n.t("js.singi_sms_login.admin.deliveries.title"))
    expect(page).to have_text("+8613800138000")
    expect(page).to have_text("+85291234567")
  end

  it "shows the success status label" do
    SingiSmsLoginDelivery.create!(
      phone: "+8613800138000",
      country_code: "86",
      provider: "test",
      status: "success",
      ip_address: "192.0.2.10",
    )

    visit("/admin/plugins/singi-sms-login/deliveries")

    expect(page).to have_text(I18n.t("js.singi_sms_login.admin.deliveries.statuses.success"))
  end

  it "shows the failed status label and error message" do
    SingiSmsLoginDelivery.create!(
      phone: "+85291234567",
      country_code: "852",
      provider: "aliyun",
      status: "failed",
      error_message: "SMS gateway timeout",
      ip_address: "192.0.2.11",
    )

    visit("/admin/plugins/singi-sms-login/deliveries")

    expect(page).to have_text(I18n.t("js.singi_sms_login.admin.deliveries.statuses.failed"))
    expect(page).to have_text("SMS gateway timeout")
  end

  it "shows an empty state when there are no deliveries" do
    visit("/admin/plugins/singi-sms-login/deliveries")

    expect(page).to have_css(".empty-state")
  end

  it "shows the provider label" do
    SingiSmsLoginDelivery.create!(
      phone: "+8613800138000",
      country_code: "86",
      provider: "aliyun",
      status: "success",
      ip_address: "192.0.2.10",
    )

    visit("/admin/plugins/singi-sms-login/deliveries")

    expect(page).to have_text(I18n.t("js.singi_sms_login.admin.deliveries.providers.aliyun"))
  end
end
