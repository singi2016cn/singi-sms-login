# frozen_string_literal: true

module SingiSmsLogin
  class ProofManager
    KEY = :singi_sms_login_proof
    TTL = 5.minutes

    def self.issue(server_session, phone:)
      expires_at = TTL.from_now.to_i
      nonce = SecureRandom.hex(16)
      data = {
        "phone" => phone,
        "nonce" => nonce,
        "expires_at" => expires_at,
        "token" => signature(phone, nonce, expires_at),
      }
      server_session.set(KEY, data, expires: TTL)
      data["token"]
    end

    def self.consume(server_session)
      data = server_session[KEY]
      server_session.delete(KEY)
      return if data.blank? || !data.is_a?(Hash)
      return if data["expires_at"].to_i <= Time.now.to_i

      expected = signature(data["phone"], data["nonce"], data["expires_at"])
      return if !ActiveSupport::SecurityUtils.secure_compare(data["token"].to_s, expected)

      data["phone"]
    end

    def self.signature(phone, nonce, expires_at)
      payload = "#{Discourse.base_url}\n#{phone}\n#{nonce}\n#{expires_at}"
      OpenSSL::HMAC.hexdigest("SHA256", GlobalSetting.safe_secret_key_base, payload)
    end

    private_class_method :signature
  end
end
