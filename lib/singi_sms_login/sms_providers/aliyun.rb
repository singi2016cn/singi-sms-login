# frozen_string_literal: true

module SingiSmsLogin
  module SmsProviders
    class Aliyun < Base
      ENDPOINT = "https://dysmsapi.aliyuncs.com/"
      REGION = "cn-hangzhou"

      def send_code(phone:, code:, country: :default)
        @uri = URI(ENDPOINT)
        params = {
          "Action" => "SendSms",
          "Format" => "JSON",
          "Version" => "2017-05-25",
          "RegionId" => REGION,
          "PhoneNumbers" => phone.e164,
          "SignName" => SiteSetting.singi_sms_login_aliyun_sign_name,
          "TemplateCode" => SiteSetting.singi_sms_login_aliyun_template_code,
          "TemplateParam" => { code: code }.to_json,
          "AccessKeyId" => SiteSetting.singi_sms_login_aliyun_access_key,
          "SignatureMethod" => "HMAC-SHA1",
          "SignatureNonce" => SecureRandom.uuid,
          "SignatureVersion" => "1.0",
          "Timestamp" => Time.now.utc.iso8601,
        }
        params["Signature"] = signature(params, SiteSetting.singi_sms_login_aliyun_access_secret)
        @uri.query = URI.encode_www_form(params)

        response = http { |connection| connection.get(@uri.request_uri) }
        result = parse_response(response)
        if result["Code"] != "OK"
          raise DeliveryError, result["Message"].presence || "Aliyun SMS delivery failed"
        end

        true
      end

      private

      def signature(params, secret)
        canonical =
          URI.encode_www_form(params.sort).gsub("+", "%20").gsub("*", "%2A").gsub("%7E", "~")
        string_to_sign = "GET&%2F&#{percent_encode(canonical)}"
        digest = OpenSSL::HMAC.digest("sha1", "#{secret}&", string_to_sign)
        Base64.strict_encode64(digest)
      end

      def percent_encode(value)
        URI.encode_www_form_component(value).gsub("+", "%20").gsub("*", "%2A").gsub("%7E", "~")
      end
    end
  end
end
