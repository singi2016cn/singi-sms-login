import {
  click,
  fillIn,
  render,
  settled,
  waitFor,
  waitUntil,
} from "@ember/test-helpers";
import { module, test } from "qunit";
import sinon from "sinon";
import DiscourseURL from "discourse/lib/url";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import pretender, { response } from "discourse/tests/helpers/create-pretender";
import SingiSmsLoginForm from "discourse/plugins/singi-sms-login/discourse/components/singi-sms-login-form";

const CODE_ENDPOINT = "/singi-sms-login-api/code";
const VERIFY_ENDPOINT = "/singi-sms-login-api/verify";

module("Singi Sms Login | Component | SingiSmsLoginForm", function (hooks) {
  setupRenderingTest(hooks, { stubRouter: true });

  hooks.beforeEach(function () {
    this.siteSettings.singi_sms_login_resend_seconds = 5;
    this.siteSettings.singi_sms_login_captcha_mode = "none";
    this.siteSettings.discourse_captcha_enabled = false;
  });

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

  test("renders the reconnect variant when reconnect query param is true", async function (assert) {
    const router = this.owner.lookup("service:router");
    router.currentRoute = { queryParams: { reconnect: "true" } };

    await render(<template><SingiSmsLoginForm /></template>);

    assert
      .dom(".singi-sms-login-form__title")
      .hasText("Bind phone number", "reconnect title is shown");
    assert
      .dom(".singi-sms-login-form__description")
      .hasText(
        "Enter your phone number to bind it to your account.",
        "reconnect description is shown"
      );
    assert
      .dom(".singi-sms-login-form__submit")
      .hasText("Bind phone", "reconnect submit label is shown");
    assert
      .dom(".singi-sms-login-form__footer")
      .doesNotExist("reconnect mode hides the alternative sign-in link");
  });

  test("country code selector has all three supported options", async function (assert) {
    await render(<template><SingiSmsLoginForm /></template>);

    assert
      .dom("select[name='countryCode'] option")
      .exists({ count: 3 }, "three country options are rendered");
    assert
      .dom("select[name='countryCode'] option[value='86']")
      .hasText("+86", "China option is present");
    assert
      .dom("select[name='countryCode'] option[value='852']")
      .hasText("+852", "Hong Kong option is present");
    assert
      .dom("select[name='countryCode'] option[value='853']")
      .hasText("+853", "Macao option is present");
  });

  test("phone validation rejects empty, too-short, and non-numeric input", async function (assert) {
    await render(<template><SingiSmsLoginForm /></template>);

    await click(".singi-sms-login-form__send");
    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Enter a valid phone number.",
        "empty phone triggers validation"
      );

    await fillIn("input[name='phone']", "12345");
    await click(".singi-sms-login-form__send");
    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Enter a valid phone number.",
        "phone with 5 digits is too short"
      );

    await fillIn("input[name='phone']", "1234567890abc");
    await click(".singi-sms-login-form__send");
    assert
      .dom(".singi-sms-login-form__alert")
      .hasText("Enter a valid phone number.", "phone with letters is rejected");
  });

  test("sends the code and starts the countdown on success", async function (assert) {
    let requestBody;
    pretender.post(CODE_ENDPOINT, (request) => {
      requestBody = new URLSearchParams(request.requestBody);
      return response({ success: true });
    });

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");

    assert.strictEqual(
      requestBody.get("country_code"),
      "86",
      "default country code is sent"
    );
    assert.strictEqual(
      requestBody.get("phone"),
      "13800138000",
      "phone number is sent to the API"
    );
    assert
      .dom(".singi-sms-login-form__send")
      .isDisabled("send button is disabled during countdown");
    assert
      .dom(".singi-sms-login-form__send")
      .hasText("Resend in 5s", "countdown is visible on the button");
  });

  test("countdown expires and re-enables the send button", async function (assert) {
    pretender.post(CODE_ENDPOINT, () => response({ success: true }));

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");

    await waitFor(".singi-sms-login-form__send:not([disabled])", {
      timeout: 20000,
    });

    assert
      .dom(".singi-sms-login-form__send")
      .isNotDisabled("send button is re-enabled after countdown expires");
    assert
      .dom(".singi-sms-login-form__send")
      .hasText("Send code", "button text reverts to Send code");
  });

  test("shows a generic error when the code request fails with an unexpected status", async function (assert) {
    pretender.post(CODE_ENDPOINT, () => response(502, {}));

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Something went wrong. Please try again.",
        "generic error is displayed"
      );
    assert
      .dom(".singi-sms-login-form__send")
      .isNotDisabled("send button is re-enabled after failure");
  });

  test("shows the rate-limited message with the server-provided wait seconds", async function (assert) {
    pretender.post(CODE_ENDPOINT, () =>
      response(429, {
        errors: ["Rate limited"],
        extras: { wait_seconds: 12 },
      })
    );

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Too many requests. Try again in 12 seconds.",
        "rate-limited message includes wait seconds"
      );
  });

  test("shows the server-returned errors array joined into one message", async function (assert) {
    pretender.post(CODE_ENDPOINT, () =>
      response(422, { errors: ["Phone format is invalid"] })
    );

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Phone format is invalid",
        "server errors are joined and displayed"
      );
  });

  test("validates the verification code before submitting", async function (assert) {
    let verifyRequested = false;
    pretender.post(VERIFY_ENDPOINT, () => {
      verifyRequested = true;
      return response({ redirect: "/t/should-never-reach" });
    });

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await fillIn("input[name='code']", "abcdef");
    await click(".singi-sms-login-form__submit");

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "The verification code is incorrect or expired.",
        "short code is rejected"
      );
    assert.false(
      verifyRequested,
      "the verify endpoint is never called when the code format is invalid"
    );
  });

  test("submits the verification code and redirects on success", async function (assert) {
    let requestBody;
    const redirect = sinon.stub(DiscourseURL, "redirectTo");

    pretender.post(VERIFY_ENDPOINT, (request) => {
      requestBody = new URLSearchParams(request.requestBody);
      return response({ redirect: "/t/verified-topic" });
    });

    try {
      await render(<template><SingiSmsLoginForm /></template>);
      await fillIn("input[name='phone']", "13800138000");
      await fillIn("input[name='code']", "123456");
      await click(".singi-sms-login-form__submit");

      assert.strictEqual(
        requestBody.get("country_code"),
        "86",
        "country code is sent with verify request"
      );
      assert.strictEqual(
        requestBody.get("phone"),
        "13800138000",
        "phone is sent with verify request"
      );
      assert.strictEqual(
        requestBody.get("code"),
        "123456",
        "verification code is sent"
      );
      assert.true(
        redirect.calledWithExactly("/t/verified-topic"),
        "the browser is redirected to the URL returned by the API"
      );
    } finally {
      redirect.restore();
    }
  });

  test("shows the server error when verification fails", async function (assert) {
    pretender.post(VERIFY_ENDPOINT, () =>
      response(422, {
        errors: ["The verification code is incorrect or expired."],
      })
    );

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await fillIn("input[name='code']", "654321");
    await click(".singi-sms-login-form__submit");

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "The verification code is incorrect or expired.",
        "server error is displayed after failed verification"
      );
    assert
      .dom(".singi-sms-login-form__submit")
      .isNotDisabled("submit button is re-enabled after failure");
  });

  test("send and submit buttons show loading indicators while requests are in flight", async function (assert) {
    let resolveRequest;
    const waitPromise = new Promise((resolve) => (resolveRequest = resolve));
    pretender.post(CODE_ENDPOINT, async () => {
      await waitPromise;
      return response({ success: true });
    });

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    const sendPromise = click(".singi-sms-login-form__send");

    await waitUntil(() =>
      document.querySelector(".singi-sms-login-form__send.is-loading")
    );
    assert
      .dom(".singi-sms-login-form__send.is-loading")
      .exists("send button shows loading state while the request is pending");

    resolveRequest();
    await sendPromise;
    await settled();

    assert
      .dom(".singi-sms-login-form__send.is-loading")
      .doesNotExist("loading indicator disappears after the request resolves");
  });

  test("previous errors are cleared when starting a new request", async function (assert) {
    pretender.post(CODE_ENDPOINT, () => response(502, {}));

    await render(<template><SingiSmsLoginForm /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText("Something went wrong. Please try again.");

    pretender.post(CODE_ENDPOINT, () => response({ success: true }));
    await click(".singi-sms-login-form__send");

    assert
      .dom(".singi-sms-login-form__alert")
      .doesNotExist("error alert is cleared before a fresh request");
  });
});
