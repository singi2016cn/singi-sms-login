import { render } from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import SingiSmsLoginForm from "discourse/plugins/singi-sms-login/discourse/components/singi-sms-login-form";

module("Singi Sms Login | Component | SingiSmsLoginForm", function (hooks) {
  setupRenderingTest(hooks);

  test("renders the phone and verification code form", async function (assert) {
    await render(<template><SingiSmsLoginForm /></template>);

    assert
      .dom(".singi-sms-login-form__title")
      .hasText("Sign in with phone", "page heading is rendered");
    assert
      .dom(".singi-sms-login-form__phone")
      .exists("country code and phone number share one group");
    assert
      .dom("select[name='countryCode']")
      .hasValue("86", "China is the default country code");
    assert.dom("input[name='phone']").exists("phone input is rendered");
    assert
      .dom("input[name='code']")
      .exists("verification code input is rendered");
    assert
      .dom(".form-kit__container-title")
      .hasText("Verification code", "code label has no optional marker");
    assert
      .dom(".singi-sms-login-form__send")
      .hasText("Send code", "send button is visible");
    assert
      .dom(".singi-sms-login-form__submit")
      .exists("submit button is visible");
  });
});
