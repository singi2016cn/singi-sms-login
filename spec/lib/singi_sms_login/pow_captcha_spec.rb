# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingiSmsLogin::PowCaptcha do
  let(:bits) { 16 }
  let(:ttl) { 300 }

  describe ".issue_challenge" do
    it "生成 16 字符 hex prefix 并写入 Redis" do
      challenge = described_class.issue_challenge(bits: bits, ttl: ttl)

      expect(challenge.prefix).to match(/\A[0-9a-f]{16}\z/)
      expect(challenge.bits).to eq(bits)
      expect(challenge.ttl).to eq(ttl)

      raw = Discourse.redis.get("#{described_class::REDIS_KEY}:#{challenge.prefix}")
      expect(raw).not_to be_nil

      store = JSON.parse(raw)
      expect(store["bits"]).to eq(bits)
    end

    it "自动校正 bits 范围 12..24" do
      c_low = described_class.issue_challenge(bits: 5, ttl: ttl)
      c_high = described_class.issue_challenge(bits: 30, ttl: ttl)
      expect(c_low.bits).to eq(12)
      expect(c_high.bits).to eq(24)
    end
  end

  describe ".verify" do
    it "正确 nonce 通过验证" do
      challenge = described_class.issue_challenge(bits: bits, ttl: ttl)
      nonce = brute_force_nonce(challenge.prefix, bits)

      result = described_class.verify(challenge.prefix, nonce)
      expect(result).to be_valid
    end

    it "错误 nonce 返回 invalid" do
      challenge = described_class.issue_challenge(bits: bits, ttl: ttl)
      result = described_class.verify(challenge.prefix, "deadbeef00000001")
      expect(result).not_to be_valid
      expect(result.error).to eq("invalid")
    end

    it "空参数返回 missing" do
      result = described_class.verify("", "")
      expect(result).not_to be_valid
      expect(result.error).to eq("missing")
    end

    it "过期 prefix 返回 expired" do
      result = described_class.verify("0000000000000000", "0000000000000001")
      expect(result).not_to be_valid
      expect(result.error).to eq("expired")
    end

    it "验证成功后立即删除，防重放" do
      challenge = described_class.issue_challenge(bits: bits, ttl: ttl)
      nonce = brute_force_nonce(challenge.prefix, bits)

      described_class.verify(challenge.prefix, nonce)

      expect(Discourse.redis.get("#{described_class::REDIS_KEY}:#{challenge.prefix}")).to be_nil
    end

    it "重放同一个 prefix 返回 expired" do
      challenge = described_class.issue_challenge(bits: bits, ttl: ttl)
      nonce = brute_force_nonce(challenge.prefix, bits)

      first = described_class.verify(challenge.prefix, nonce)
      second = described_class.verify(challenge.prefix, nonce)

      expect(first).to be_valid
      expect(second).not_to be_valid
    end
  end

  describe ".leading_zeros?" do
    it "前 16 bit 全 0" do
      expect(described_class.leading_zeros?("0000abcd...", 16)).to be true
      expect(described_class.leading_zeros?("0001abcd...", 16)).to be false
    end

    it "处理非整字节边界 (例如 13 bit)" do
      expect(described_class.leading_zeros?("0000abcd...", 13)).to be true
      expect(described_class.leading_zeros?("0001abcd...", 13)).to be true
      expect(described_class.leading_zeros?("0002abcd...", 13)).to be true
      expect(described_class.leading_zeros?("0008abcd...", 13)).to be false
    end

    it "bits=0 总是 true" do
      expect(described_class.leading_zeros?("abcdef0123456789", 0)).to be true
    end
  end

  def brute_force_nonce(prefix, bits)
    max = [2**(bits + 3), 10_000_000].min
    (0..max).each do |n|
      nonce = n.to_s(16).rjust(16, "0")
      hash = described_class.sha256_hex("#{prefix}#{nonce}")
      return nonce if described_class.leading_zeros?(hash, bits)
    end
    raise "nonce not found within #{max} iterations (bits=#{bits})"
  end
end
