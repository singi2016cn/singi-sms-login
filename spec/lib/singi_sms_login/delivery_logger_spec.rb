# frozen_string_literal: true

RSpec.describe SingiSmsLogin::DeliveryLogger do
  before { SiteSetting.singi_sms_login_enable_delivery_logging = true }

  it "stores the delivery attempt with request context" do
    phone = SingiSmsLogin::PhoneNumber.parse("+8613800138000")

    expect {
      described_class.call(
        phone: phone,
        status: "failed",
        error_message: "provider timeout",
        ip_address: "127.0.0.1",
        user_id: 42,
      )
    }.to change { SingiSmsLoginDelivery.count }.by(1)

    log = SingiSmsLoginDelivery.last
    expect(log.phone).to eq("+8613800138000")
    expect(log.country_code).to eq("86")
    expect(log.status).to eq("failed")
    expect(log.error_message).to eq("provider timeout")
    expect(log.ip_address).to eq("127.0.0.1")
    expect(log.user_id).to eq(42)
  end

  it "accepts a raw phone string for invalid numbers" do
    described_class.call(phone: "abc", status: "invalid_phone")

    expect(SingiSmsLoginDelivery.last.phone).to eq("abc")
  end

  it "uses an explicit country code when the phone cannot be parsed" do
    described_class.call(phone: "12345", status: "invalid_phone", country_code: "852")

    expect(SingiSmsLoginDelivery.last.country_code).to eq("852")
  end

  it "still records an attempt when the submitted phone is blank" do
    expect { described_class.call(phone: "", status: "invalid_phone") }.to change {
      SingiSmsLoginDelivery.count
    }.by(1)

    expect(SingiSmsLoginDelivery.last.phone).to eq("unknown")
  end

  it "truncates an oversized submitted phone" do
    described_class.call(phone: "1" * 200, status: "invalid_phone")

    expect(SingiSmsLoginDelivery.last.phone.length).to eq(described_class::MAX_PHONE_LENGTH)
  end
end
