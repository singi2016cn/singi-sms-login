# frozen_string_literal: true

module SingiSmsLogin
  module SmsProviders
    class Test < Base
      def send_code(phone:, code:, country: :default)
        Rails.logger.info(
          "singi-sms-login: [test provider] verification code for #{phone.e164} is #{code}. " \
            "No SMS was sent.",
        )

        true
      end
    end
  end
end
