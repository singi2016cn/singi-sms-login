import { click, fillIn, render, waitUntil } from "@ember/test-helpers";
import { module, test } from "qunit";
import ModalContainer from "discourse/components/modal-container";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import pretender, { response } from "discourse/tests/helpers/create-pretender";
import SingiSmsLoginForm from "discourse/plugins/singi-sms-login/discourse/components/singi-sms-login-form";

const CHALLENGE_ENDPOINT = "/singi-sms-login-api/pow/challenge";
const CODE_ENDPOINT = "/singi-sms-login-api/code";

module("Component | SingiSmsLoginForm | Captcha", function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function () {
    this.siteSettings.singi_sms_login_resend_seconds = 5;
    this.siteSettings.singi_sms_login_captcha_mode = "pow_auto";
    this.siteSettings.singi_sms_login_captcha_fallback = "auto";
    this.siteSettings.singi_sms_login_pow_bits = 12;
    this.siteSettings.singi_sms_login_rucaptcha_length = 5;
    this.siteSettings.discourse_captcha_enabled = false;
  });

  async function fillPhoneAndSend() {
    await render(<template><SingiSmsLoginForm /><ModalContainer /></template>);
    await fillIn("input[name='phone']", "13800138000");
    await click(".singi-sms-login-form__send");
  }

  test("pow_auto solves the challenge and sends the proof with the code request", async function (assert) {
    let codeBody;

    pretender.get(CHALLENGE_ENDPOINT, () =>
      response({ prefix: "deadbeefcafebabe", bits: 12, ttl: 300 })
    );
    pretender.post(CODE_ENDPOINT, (request) => {
      codeBody = new URLSearchParams(request.requestBody);
      return response({ success: true });
    });

    await fillPhoneAndSend();
    await waitUntil(() => codeBody, { timeout: 10000 });

    assert.strictEqual(
      codeBody.get("pow_prefix"),
      "deadbeefcafebabe",
      "the challenge prefix is sent back"
    );
    assert
      .dom(".singi-sms-login-form__send")
      .hasText("Resend in 5s", "the countdown starts after a verified request");
  });

  test("pow_only surfaces an error and never posts the code when the challenge fails", async function (assert) {
    this.siteSettings.singi_sms_login_captcha_mode = "pow_only";
    let codeRequested = false;

    pretender.get(CHALLENGE_ENDPOINT, () => response(503, {}));
    pretender.post(CODE_ENDPOINT, () => {
      codeRequested = true;
      return response({ success: true });
    });

    await fillPhoneAndSend();

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Something went wrong. Please try again.",
        "pow_only shows an error instead of degrading"
      );
    assert.false(
      codeRequested,
      "no code is requested when the proof could not be produced"
    );
  });

  test("pow_auto degrades to discourse-captcha when the challenge fails", async function (assert) {
    this.siteSettings.discourse_captcha_enabled = true;
    this.siteSettings.discourse_captcha_provider = "hcaptcha";
    let codeBody;

    pretender.get(CHALLENGE_ENDPOINT, () => response(503, {}));
    pretender.post(CODE_ENDPOINT, (request) => {
      codeBody = new URLSearchParams(request.requestBody);
      return response({ success: true });
    });

    await fillPhoneAndSend();
    await waitUntil(() => codeBody, { timeout: 10000 });

    assert.strictEqual(
      codeBody.get("captcha"),
      "discourse",
      "the code request is delegated to the discourse-captcha provider"
    );
  });

  test("pow_auto surfaces an error when no fallback provider is available", async function (assert) {
    this.siteSettings.singi_sms_login_captcha_fallback = "none";
    this.siteSettings.discourse_captcha_enabled = true;
    let codeRequested = false;

    pretender.get(CHALLENGE_ENDPOINT, () => response(503, {}));
    pretender.post(CODE_ENDPOINT, () => {
      codeRequested = true;
      return response({ success: true });
    });

    await fillPhoneAndSend();

    assert
      .dom(".singi-sms-login-form__alert")
      .hasText(
        "Something went wrong. Please try again.",
        "the PoW failure is reported when there is nothing to degrade to"
      );
    assert.false(
      codeRequested,
      "no code is requested without a solved captcha"
    );
  });

  test("rucaptcha mode opens a modal and submits the answer", async function (assert) {
    this.siteSettings.singi_sms_login_captcha_mode = "rucaptcha";
    let codeBody;

    pretender.get("/rucaptcha", () => response({}));
    pretender.post(CODE_ENDPOINT, (request) => {
      codeBody = new URLSearchParams(request.requestBody);
      return response({ success: true });
    });

    await fillPhoneAndSend();

    assert.dom(".d-modal").exists("the graphic captcha is shown in a modal");
    assert.strictEqual(
      codeBody,
      undefined,
      "the code is not posted before the answer is entered"
    );
    assert
      .dom(".singi-sms-login-captcha__image")
      .hasAttribute(
        "src",
        /^\/rucaptcha\?t=\d+$/,
        "the gem image endpoint is used"
      );

    await fillIn(".singi-sms-login-captcha__input", "12345");
    await click(".d-modal .btn-primary");

    assert.strictEqual(
      codeBody.get("rucaptcha_code"),
      "12345",
      "the typed answer is sent with the code request"
    );
    assert.dom(".d-modal").doesNotExist("the modal closes after success");
    assert
      .dom("input[name='code']")
      .hasValue("", "the SMS code field is untouched");
  });

  test("none mode posts the code without any captcha round trip", async function (assert) {
    this.siteSettings.singi_sms_login_captcha_mode = "none";
    let challengeRequested = false;
    let codeBody;

    pretender.get(CHALLENGE_ENDPOINT, () => {
      challengeRequested = true;
      return response({ prefix: "deadbeefcafebabe", bits: 12, ttl: 300 });
    });
    pretender.post(CODE_ENDPOINT, (request) => {
      codeBody = new URLSearchParams(request.requestBody);
      return response({ success: true });
    });

    await fillPhoneAndSend();
    await waitUntil(() => codeBody, { timeout: 10000 });

    assert.false(
      challengeRequested,
      "no challenge is fetched when captcha is off"
    );
    assert.strictEqual(
      codeBody.get("phone"),
      "13800138000",
      "the code request carries the phone number"
    );
    assert.strictEqual(
      codeBody.get("pow_prefix"),
      null,
      "no proof is attached when captcha is off"
    );
  });
});
