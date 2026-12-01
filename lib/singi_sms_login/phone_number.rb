# frozen_string_literal: true

module SingiSmsLogin
  class PhoneNumber
    class InvalidNumber < StandardError
    end

    VIRTUAL_EMAIL_DOMAIN = "sms.invalid"

    attr_reader :country_code, :national_number

    def self.parse(input, country_code: nil)
      raw = input.to_s.strip
      raise InvalidNumber if raw.blank?

      digits = raw.delete("^0-9")
      raise InvalidNumber if digits.blank?

      international = raw.start_with?("+") || raw.start_with?("00")
      code, national =
        if international
          international_digits = raw.start_with?("00") ? digits.sub(/\A00/, "") : digits
          matched_code = match_country_code(international_digits)
          raise InvalidNumber if matched_code.blank?

          [matched_code, international_digits[matched_code.length..]]
        else
          resolve_local_number(digits, country_code)
        end

      config = CountryRegistry.find(code)
      raise InvalidNumber if config.blank?
      raise InvalidNumber if national.blank? || !config[:national_pattern].match?(national)

      new(code, national)
    end

    def self.from_e164(value)
      parse(value)
    end

    def self.match_country_code(digits)
      CountryRegistry.codes.find { |code| digits.start_with?(code) }
    end

    def self.resolve_local_number(digits, country_code)
      selected = country_code.to_s.delete("^0-9")
      selected = CountryRegistry.default_code if selected.blank?
      raise InvalidNumber if CountryRegistry.find(selected).blank?

      matched = match_country_code(digits)
      if matched.present?
        matched_config = CountryRegistry.find(matched)
        national = digits[matched.length..]
        if national.present? && matched_config[:national_pattern].match?(national)
          return matched, national
        end
      end

      [selected, digits]
    end

    private_class_method :match_country_code, :resolve_local_number

    def initialize(country_code, national_number)
      @country_code = country_code
      @national_number = national_number
    end

    def e164
      "+#{country_code}#{national_number}"
    end

    def virtual_email(domain: VIRTUAL_EMAIL_DOMAIN)
      "#{country_code}#{national_number}@#{domain}"
    end

    def profile
      CountryRegistry.profile_for(country_code)
    end

    def masked
      return "+#{country_code}#{national_number}" if national_number.length < 8

      prefix = national_number.first(2)
      suffix = national_number.last(4)
      masked_length = national_number.length - prefix.length - suffix.length
      "+#{country_code}#{prefix}#{"*" * masked_length}#{suffix}"
    end

    def to_s
      e164
    end
  end
end
