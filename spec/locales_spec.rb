# frozen_string_literal: true

RSpec.describe SingiSmsLogin do
  it "defines provider titles under the js.login namespace" do
    %w[en zh_CN].each do |locale|
      path = Rails.root.join("plugins/singi-sms-login/config/locales/client.#{locale}.yml")
      data = YAML.load_file(path)

      expect(data.dig(locale, "js", "login", "singi_sms_login", "title")).to be_present
    end
  end
end
