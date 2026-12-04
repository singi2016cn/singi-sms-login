# frozen_string_literal: true

require_relative "country_registry"
require_relative "phone_number"
require_relative "proof_manager"

module SingiSmsLogin
  class OmniAuthStrategy
    include OmniAuth::Strategy

    option :name, "singi_sms_login"
    option :email_domain, PhoneNumber::VIRTUAL_EMAIL_DOMAIN

    def request_phase
      query = {}
      query[:reconnect] = "true" if request.params["reconnect"].present?
      query[:origin] = request.params["origin"] if request.params["origin"].present?
      redirect query.empty? ? "/singi-sms-login" : "/singi-sms-login?#{query.to_query}"
    end

    def callback_phase
      @verified_phone = ProofManager.consume(request.server_session)
      if @verified_phone.blank?
        return(
          fail!(:proof_invalid, StandardError.new("Phone verification proof is missing or expired"))
        )
      end

      super
    end

    uid { @verified_phone }

    info do
      phone = PhoneNumber.from_e164(@verified_phone)
      {
        email: phone.virtual_email(domain: options.email_domain),
        nickname: "user#{phone.national_number.last(4)}",
        name: nil,
      }
    end

    extra { { phone: @verified_phone } }

    def callback_url
      full_host + script_name + callback_path
    end
  end
end
