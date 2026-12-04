# frozen_string_literal: true

module SingiSmsLogin
  module SmsProviders
    class Base
      class DeliveryError < StandardError
      end

      def send_code(phone:, code:, country: :default)
        raise NotImplementedError
      end

      private

      def validate_endpoint!(uri)
        raise DeliveryError, "Invalid SMS endpoint" if !FinalDestination.new(uri.to_s).validate_uri
      end

      def parse_response(response)
        JSON.parse(response.body.presence || "{}")
      rescue JSON::ParserError => e
        raise DeliveryError,
              "Invalid SMS provider response: #{response.body.truncate(200)} (#{e.message})"
      end

      def http
        FinalDestination::HTTP.start(
          @uri.host,
          @uri.port,
          use_ssl: @uri.scheme == "https",
          open_timeout: 5,
          read_timeout: 5,
          write_timeout: 5,
        ) { |connection| yield connection }
      end
    end
  end
end
