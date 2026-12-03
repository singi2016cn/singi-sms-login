# frozen_string_literal: true

RSpec.describe SingiSmsLogin::SmsSender do
  describe "the test provider" do
    before { SiteSetting.singi_sms_login_provider = "test" }

    it "logs the verification code without sending an SMS" do
      phone = SingiSmsLogin::PhoneNumber.parse("+8613800138000")
      allow(Rails.logger).to receive(:info)

      expect(described_class.call(phone: phone, code: "123456")).to eq(true)
      expect(Rails.logger).to have_received(:info).with(/test provider.*\+8613800138000.*123456/)
    end
  end
end
