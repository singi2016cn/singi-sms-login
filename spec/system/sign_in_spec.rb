# frozen_string_literal: true

RSpec.describe "SMS sign-in" do
  fab!(:user)

  let(:sms_page) { PageObjects::Pages::SingiSmsLoginPage.new }

  before do
    enable_current_plugin
    SiteSetting.singi_sms_login_provider = "test"
    SiteSetting.singi_sms_login_resend_seconds = 10
    SiteSetting.singi_sms_login_enable_delivery_logging = true
    SiteSetting.singi_sms_login_captcha_mode = "none"
  end

  describe "login page discovery" do
    it "shows the Phone login button on the Discourse login page" do
      visit("/login")
      expect(page).to have_css(".btn.btn-social.singi_sms_login")
    end
  end

  describe "send code flow" do
    it "creates a delivery record after sending a code" do
      sms_page.visit_page
      expect(sms_page.has_page_loaded?).to eq(true)

      sms_page.fill_phone("13800138000")
      sms_page.click_send_code

      delivery = SingiSmsLoginDelivery.where(phone: "+8613800138000").order(created_at: :desc).first
      expect(delivery).to be_present
      expect(delivery.status).to eq("success")
    end

    it "disables the send button while countdown is active" do
      sms_page.visit_page
      sms_page.fill_phone("13800138000")
      sms_page.click_send_code

      expect(sms_page.has_countdown?).to eq(true)
    end

    it "shows an error for an invalid phone number format" do
      sms_page.visit_page
      sms_page.fill_phone("12345")
      sms_page.click_send_code

      expect(sms_page.has_error?(I18n.t("js.singi_sms_login.errors.invalid_phone"))).to eq(true)
    end
  end

  describe "verify code flow" do
    it "shows an error for an incorrect verification code" do
      sms_page.visit_page
      sms_page.fill_phone("13800138000")
      sms_page.click_send_code

      sms_page.fill_verification_code("000000")
      sms_page.click_submit

      expect(sms_page.has_error?(I18n.t("js.singi_sms_login.errors.invalid_code"))).to eq(true)
    end
  end

  describe "reconnect flow" do
    it "shows reconnect title when reconnect=true is present" do
      visit("/singi-sms-login?reconnect=true")

      expect(page).to have_text(I18n.t("js.singi_sms_login.connect.title"))
    end
  end
end
