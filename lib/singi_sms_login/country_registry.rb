# frozen_string_literal: true

module SingiSmsLogin
  module CountryRegistry
    COUNTRIES = {
      "86" => {
        name: "China",
        national_pattern: /\A1[3-9]\d{9}\z/,
        provider_profile: :cn,
      },
      "852" => {
        name: "Hong Kong",
        national_pattern: /\A\d{8}\z/,
        provider_profile: :hk,
      },
      "853" => {
        name: "Macau",
        national_pattern: /\A\d{8}\z/,
        provider_profile: :mo,
      },
    }.freeze

    DEFAULT_COUNTRY_CODE = "86"

    def self.all
      COUNTRIES
    end

    def self.codes
      COUNTRIES.keys.sort_by { |code| [-code.length, code] }
    end

    def self.find(code)
      COUNTRIES[code.to_s]
    end

    def self.default_code
      DEFAULT_COUNTRY_CODE
    end

    def self.profile_for(code)
      find(code)&.fetch(:provider_profile, :default) || :default
    end
  end
end
