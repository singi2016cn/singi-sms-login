# frozen_string_literal: true

RSpec.describe Jobs::SingiSmsLogin::PruneDeliveries do
  it "removes deliveries past the retention period" do
    SiteSetting.singi_sms_login_log_retention = "custom"
    SiteSetting.singi_sms_login_log_retention_days = 10

    old =
      SingiSmsLoginDelivery.create!(
        phone: "+8613800138000",
        country_code: "86",
        provider: "aliyun",
        status: "success",
        created_at: 20.days.ago,
        updated_at: 20.days.ago,
      )
    recent =
      SingiSmsLoginDelivery.create!(
        phone: "+8613800138000",
        country_code: "86",
        provider: "aliyun",
        status: "success",
      )

    described_class.new.execute({})

    expect(SingiSmsLoginDelivery.exists?(old.id)).to eq(false)
    expect(SingiSmsLoginDelivery.exists?(recent.id)).to eq(true)
  end
end
