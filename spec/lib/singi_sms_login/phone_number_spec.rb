# frozen_string_literal: true

RSpec.describe SingiSmsLogin::PhoneNumber do
  describe ".parse" do
    it "normalizes supported numbers to E.164" do
      expect(described_class.parse("+8613800138000").e164).to eq("+8613800138000")
      expect(described_class.parse("8613800138000").e164).to eq("+8613800138000")
      expect(described_class.parse("138 0013 8000").e164).to eq("+8613800138000")
      expect(described_class.parse("+852 9123 4567").e164).to eq("+85291234567")
      expect(described_class.parse("66123456", country_code: "853").e164).to eq("+85366123456")
    end

    it "rejects malformed and unsupported numbers" do
      ["", "abc", "+441234567890", "+8612345", "+85212345"].each do |input|
        expect { described_class.parse(input) }.to raise_error(described_class::InvalidNumber)
      end
    end
  end

  describe "#virtual_email" do
    it "uses E.164 digits without the plus sign on the reserved invalid TLD" do
      expect(described_class.parse("+8613800138000").virtual_email).to eq(
        "8613800138000@sms.invalid",
      )
      expect(described_class.parse("+85291234567").virtual_email).to eq("85291234567@sms.invalid")
    end
  end

  describe "#masked" do
    it "only shows the last four digits" do
      expect(described_class.parse("+8613800138000").masked).to eq("+8613*****8000")
    end
  end
end
