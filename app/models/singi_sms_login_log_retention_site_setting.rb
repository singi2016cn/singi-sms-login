# frozen_string_literal: true

require_dependency "enum_site_setting"

class SingiSmsLoginLogRetentionSiteSetting < EnumSiteSetting
  def self.valid_value?(val)
    values.any? { |value| value[:value] == val }
  end

  def self.values
    @values ||= [
      { name: "singi_sms_login.log_retention.forever", value: "forever" },
      { name: "singi_sms_login.log_retention.one_month", value: "one_month" },
      { name: "singi_sms_login.log_retention.three_months", value: "three_months" },
      { name: "singi_sms_login.log_retention.six_months", value: "six_months" },
      { name: "singi_sms_login.log_retention.one_year", value: "one_year" },
      { name: "singi_sms_login.log_retention.custom", value: "custom" },
    ]
  end

  def self.translate_names?
    true
  end
end
