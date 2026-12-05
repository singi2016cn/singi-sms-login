# frozen_string_literal: true

module SingiSmsLogin
  module PowCaptcha
    PREFIX_LEN = 16
    NONCE_HEX = 16
    REDIS_KEY = "singi_sms_login:pow"

    class Challenge
      attr_reader :prefix, :bits, :ttl

      def initialize(prefix:, bits:, ttl:)
        @prefix = prefix
        @bits = bits
        @ttl = ttl
      end

      def as_json(*)
        { prefix: @prefix, bits: @bits, ttl: @ttl }
      end
    end

    class Verification
      attr_reader :valid, :error

      def initialize(valid:, error: nil)
        @valid = valid
        @error = error
      end

      def valid? = @valid
    end

    def self.issue_challenge(bits:, ttl:)
      bits = bits.to_i.clamp(12, 24)
      ttl = ttl.to_i.clamp(60, 900)

      prefix = OpenSSL::Random.random_bytes(PREFIX_LEN / 2).unpack1("H*")
      store = { bits: bits, issued_at: Time.now.to_i, ttl: ttl }

      Discourse.redis.setex("#{REDIS_KEY}:#{prefix}", ttl, store.to_json)

      Challenge.new(prefix: prefix, bits: bits, ttl: ttl)
    end

    def self.verify(prefix, nonce)
      return Verification.new(valid: false, error: "missing") if prefix.blank? || nonce.blank?

      raw = Discourse.redis.get("#{REDIS_KEY}:#{prefix}")
      return Verification.new(valid: false, error: "expired") if raw.nil?

      store = JSON.parse(raw)
      bits = store["bits"].to_i

      Discourse.redis.del("#{REDIS_KEY}:#{prefix}")

      hash = sha256_hex("#{prefix}#{nonce}")

      return Verification.new(valid: true) if leading_zeros?(hash, bits)

      Verification.new(valid: false, error: "invalid")
    rescue JSON::ParserError
      Verification.new(valid: false, error: "expired")
    end

    def self.delete_challenge(prefix)
      Discourse.redis.del("#{REDIS_KEY}:#{prefix}")
    end

    def self.sha256_hex(data)
      OpenSSL::Digest::SHA256.hexdigest(data)
    end

    def self.leading_zeros?(hex, bits)
      return true if bits <= 0
      return false if hex.length * 4 < bits

      full_zero_chars = bits / 4
      remaining_bits = bits % 4

      return false unless hex.start_with?("0" * full_zero_chars)

      if remaining_bits > 0
        nibble = hex[full_zero_chars]
        return false if nibble.nil?
        nibble_val = nibble.to_i(16)
        mask = (0xF << (4 - remaining_bits)) & 0xF
        return false unless (nibble_val & mask) == 0
      end

      true
    end
  end
end
