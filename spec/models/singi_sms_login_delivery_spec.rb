# frozen_string_literal: true

RSpec.describe SingiSmsLoginDelivery do
  def create_delivery(attrs = {})
    described_class.create!(
      { phone: "+8613800138000", country_code: "86", provider: "aliyun", status: "success" }.merge(
        attrs,
      ),
    )
  end

  describe ".retention_days" do
    it "returns nil when logs are kept forever" do
      SiteSetting.singi_sms_login_log_retention = "forever"

      expect(described_class.retention_days).to eq(nil)
    end

    it "maps preset retention values to days" do
      SiteSetting.singi_sms_login_log_retention = "three_months"

      expect(described_class.retention_days).to eq(90)
    end

    it "uses the custom days setting" do
      SiteSetting.singi_sms_login_log_retention = "custom"
      SiteSetting.singi_sms_login_log_retention_days = 45

      expect(described_class.retention_days).to eq(45)
    end
  end

  describe "retention cleanup" do
    it "deletes records older than the retention period" do
      SiteSetting.singi_sms_login_log_retention = "custom"
      SiteSetting.singi_sms_login_log_retention_days = 10

      old = create_delivery(created_at: 20.days.ago, updated_at: 20.days.ago)
      create_delivery(created_at: 1.day.ago, updated_at: 1.day.ago)

      expect { create_delivery }.not_to raise_error
      expect(described_class.exists?(old.id)).to eq(false)
    end
  end

  describe "filters" do
    it "filters by phone, status and provider" do
      create_delivery
      create_delivery(phone: "+85291234567", country_code: "852", status: "failed")
      create_delivery(provider: "tencent")

      expect(described_class.with_phone("3800").count).to eq(2)
      expect(described_class.with_status("failed").count).to eq(1)
      expect(described_class.with_provider("tencent").count).to eq(1)
    end
  end
end
