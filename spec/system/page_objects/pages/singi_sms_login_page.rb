# frozen_string_literal: true

module PageObjects
  module Pages
    class SingiSmsLoginPage < PageObjects::Pages::Base
      def visit_page
        visit("/singi-sms-login")
        self
      end

      def has_page_loaded?
        has_css?(".singi-sms-login-form")
      end

      def fill_phone(number)
        find(".singi-sms-login-form__phone input").fill_in(with: number)
        self
      end

      def select_country(code)
        find(".singi-sms-login-form__phone select").select(code)
        self
      end

      def click_send_code
        find(".singi-sms-login-form__send").click
        self
      end

      def fill_verification_code(code)
        find(".singi-sms-login-form__code input").fill_in(with: code)
        self
      end

      def click_submit
        find(".singi-sms-login-form__submit").click
        self
      end

      def has_error?(message = nil)
        if message
          has_css?(".singi-sms-login-form__alert", text: message)
        else
          has_css?(".singi-sms-login-form__alert")
        end
      end

      def has_countdown?
        has_css?(".singi-sms-login-form__send:disabled")
      end

      def has_countdown_text?(text)
        has_css?(".singi-sms-login-form__send", text: text)
      end

      def click_alt_login
        click_link(I18n.t("js.singi_sms_login.sign_in.other_methods"))
        self
      end
    end
  end
end
