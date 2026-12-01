# frozen_string_literal: true

module SingiSmsLogin
  module SmsProviders
    class Tencent < Base
      ENDPOINT = "https://sms.tencentcloudapi.com/"
      SERVICE = "sms"
      HOST = "sms.tencentcloudapi.com"
      VERSION = "2020-09-23"
      REGION = "ap-guangzhou"
      SIGNED_HEADERS = "content-type;host"

      def send_code(phone:, code:, country: :default)
        @uri = URI(ENDPOINT)
        secret_id = SiteSetting.singi_sms_login_tencent_secret_id
        secret_key = SiteSetting.singi_sms_login_tencent_secret_key
        timestamp = Time.now.to_i
        date = Time.at(timestamp).utc.strftime("%Y-%m-%d")

        payload = {
          PhoneNumberSet: [phone.e164],
          SmsSdkAppId: SiteSetting.singi_sms_login_tencent_sdk_app_id,
          SignName: SiteSetting.singi_sms_login_tencent_sign_name,
          TemplateID: SiteSetting.singi_sms_login_tencent_template_id,
          TemplateParamSet: [code],
        }.to_json

        headers = {
          "Authorization" => authorization(secret_id, secret_key, date, timestamp, payload),
          "Content-Type" => "application/json; charset=utf-8",
          "Host" => HOST,
          "X-TC-Action" => "SendSms",
          "X-TC-Region" => REGION,
          "X-TC-Timestamp" => timestamp.to_s,
          "X-TC-Version" => VERSION,
        }

        response = http { |connection| connection.post(@uri.request_uri, payload, headers) }
        result = parse_response(response)
        error = result.dig("Response", "Error")
        if error.present?
          raise DeliveryError, error["Message"].presence || "Tencent SMS delivery failed"
        end

        true
      end

      private

      def authorization(secret_id, secret_key, date, timestamp, payload)
        credential_scope = "#{date}/#{SERVICE}/tc3_request"
        canonical_request = <<~TEXT.strip
          POST
          /

          content-type:application/json; charset=utf-8
          host:#{HOST}

          #{SIGNED_HEADERS}
          #{Digest::SHA256.hexdigest(payload)}
        TEXT

        string_to_sign = <<~TEXT.strip
          TC3-HMAC-SHA256
          #{timestamp}
          #{credential_scope}
          #{Digest::SHA256.hexdigest(canonical_request)}
        TEXT

        secret_date = OpenSSL::HMAC.digest("sha256", "TC3#{secret_key}", date)
        secret_service = OpenSSL::HMAC.digest("sha256", secret_date, SERVICE)
        secret_signing = OpenSSL::HMAC.digest("sha256", secret_service, "tc3_request")
        signature = OpenSSL::HMAC.hexdigest("sha256", secret_signing, string_to_sign)

        "TC3-HMAC-SHA256 Credential=#{secret_id}/#{credential_scope}, SignedHeaders=#{SIGNED_HEADERS}, Signature=#{signature}"
      end
    end
  end
end
