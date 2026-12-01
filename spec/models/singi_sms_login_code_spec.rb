# frozen_string_literal: true

RSpec.describe SingiSmsLoginCode do
  let(:phone) { "+8613800138000" }

  describe ".generate!" do
    it "stores a hashed code and replaces the previous code for the phone" do
      first = described_class.generate!(phone: phone, ttl: 5.minutes)
      second = described_class.generate!(phone: phone, ttl: 5.minutes)

      expect(described_class.for_phone(phone).count).to eq(1)
      expect(described_class.for_phone(phone).sole.code_hash).to eq(
        described_class.hash_code(second.code),
      )
      expect(described_class.for_phone(phone).sole.code_hash).not_to eq(first.code_hash)
    end
  end

  describe "#verify" do
    let(:record) { described_class.generate!(phone: phone, ttl: 5.minutes) }

    it "accepts the correct code once and consumes it" do
      expect(record.verify(record.code, max_attempts: 5)).to eq(true)
      expect(record.consume!).to eq(true)
      expect(record.verify(record.code, max_attempts: 5)).to eq(false)
    end

    it "rejects wrong codes after the attempt limit" do
      5.times { record.verify("000000", max_attempts: 5) }

      expect(record.reload.attempts).to eq(5)
      expect(record.verify(record.code, max_attempts: 5)).to eq(false)
    end
  end
end
