import { render } from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import SingiSmsLoginForm from "discourse/plugins/singi-sms-login/discourse/components/singi-sms-login-form";

module("Singi Sms Login | Component | SingiSmsLoginForm", function (hooks) {
  setupRenderingTest(hooks);

  test("renders the two-row phone and code form", async function (assert) {
    await render(<template><SingiSmsLoginForm /></template>);

    assert
      .dom(".singi-sms-login-form__row")
      .exists({ count: 2 }, "two rows are rendered");
    assert.dom("select").hasValue("86", "China is the default country code");
    assert.dom("input[type='tel']").exists("phone input is rendered");
    assert
      .dom("input[type='text']")
      .exists("verification code input is rendered");
    assert
      .dom(".singi-sms-login-form__send")
      .hasText("Send code", "send button is visible");
    assert
      .dom(".singi-sms-login-form__submit")
      .exists("submit button is visible");
  });
});
