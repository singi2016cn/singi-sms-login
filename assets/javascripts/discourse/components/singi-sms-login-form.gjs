import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { LinkTo } from "@ember/routing";
import { service } from "@ember/service";
import Form from "discourse/components/form";
import PluginOutlet from "discourse/components/plugin-outlet";
import lazyHash from "discourse/helpers/lazy-hash";
import { ajax } from "discourse/lib/ajax";
import DiscourseURL from "discourse/lib/url";
import { applyBehaviorTransformer } from "discourse/lib/transformer";
import DButton from "discourse/ui-kit/d-button";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

const COUNTRIES = ["86", "852", "853"];

function errorMessage(error) {
  const payload = error?.jqXHR?.responseJSON;
  const wait = payload?.extras?.wait_seconds;
  if (wait) {
    return i18n("js.singi_sms_login.errors.rate_limited", { seconds: wait });
  }

  const errors = payload?.errors;
  if (Array.isArray(errors) && errors.length > 0) {
    return errors.join(" ");
  }

  return i18n("js.singi_sms_login.errors.generic");
}

export default class SingiSmsLoginForm extends Component {
  @service a11y;
  @service router;
  @service siteSettings;

  @tracked sending = false;
  @tracked verifying = false;
  @tracked countdown = 0;
  @tracked error = "";
  @tracked formApi;

  formData = { countryCode: "86", phone: "", code: "" };
  #timer;

  willDestroy() {
    clearInterval(this.#timer);
    super.willDestroy(...arguments);
  }

  get isReconnecting() {
    return this.router.currentRoute?.queryParams?.reconnect === "true";
  }

  get countryOptions() {
    return COUNTRIES.map((value) => ({
      value,
      name: i18n(`js.singi_sms_login.countries.${value}`),
    }));
  }

  get sendDisabled() {
    return this.sending || this.countdown > 0;
  }

  @action
  registerFormApi(api) {
    this.formApi = api;
  }

  @action
  async sendCode() {
    this.error = "";

    const phone = this.formApi?.get("phone");
    const countryCode = this.formApi?.get("countryCode") ?? "86";

    if (!/^\d{6,15}$/.test(phone ?? "")) {
      this.error = i18n("js.singi_sms_login.errors.invalid_phone");
      return;
    }

    this.sending = true;

    const request = () =>
      ajax("/singi-sms-login-api/code", {
        type: "POST",
        data: {
          country_code: countryCode,
          phone,
        },
      });

    try {
      const result = this.siteSettings.discourse_captcha_enabled
        ? await applyBehaviorTransformer("request-login-code", request, {
            context: "login",
          })
        : await request();

      if (result?.success === false) {
        this.error = result.message;
        return;
      }

      this.#startCountdown();
      this.a11y.announce(i18n("js.singi_sms_login.sign_in.code_sent"));
    } catch (e) {
      this.error = errorMessage(e);
    } finally {
      this.sending = false;
    }
  }

  @action
  async submit(data) {
    this.error = "";

    const code = data?.code;

    if (!/^\d{6}$/.test(code ?? "")) {
      this.error = i18n("js.singi_sms_login.errors.invalid_code");
      return;
    }

    this.verifying = true;

    try {
      const result = await ajax("/singi-sms-login-api/verify", {
        type: "POST",
        data: {
          country_code: data?.countryCode ?? "86",
          phone: data?.phone,
          code,
        },
      });
      DiscourseURL.redirectTo(result.redirect);
    } catch (e) {
      this.error = errorMessage(e);
      this.verifying = false;
    }
  }

  #startCountdown() {
    this.countdown = this.siteSettings.singi_sms_login_resend_seconds || 60;
    clearInterval(this.#timer);
    this.#timer = setInterval(() => {
      this.countdown -= 1;
      if (this.countdown <= 0) {
        clearInterval(this.#timer);
        this.countdown = 0;
      }
    }, 1000);
  }

  <template>
    <section
      aria-labelledby="singi-sms-login-title"
      class="singi-sms-login-form"
    >
      <header class="singi-sms-login-form__header">
        <span aria-hidden="true" class="singi-sms-login-form__icon">
          {{dIcon "mobile-screen-button"}}
        </span>
        <h1 class="singi-sms-login-form__title" id="singi-sms-login-title">
          {{#if this.isReconnecting}}
            {{i18n "js.singi_sms_login.connect.title"}}
          {{else}}
            {{i18n "js.singi_sms_login.sign_in.title"}}
          {{/if}}
        </h1>
        <p class="singi-sms-login-form__description">
          {{#if this.isReconnecting}}
            {{i18n "js.singi_sms_login.connect.description"}}
          {{else}}
            {{i18n "js.singi_sms_login.sign_in.description"}}
          {{/if}}
        </p>
      </header>

      {{#if this.error}}
        <div class="alert alert-error singi-sms-login-form__alert" role="alert">
          {{dIcon "triangle-exclamation"}}
          <span>{{this.error}}</span>
        </div>
      {{/if}}

      <Form
        class="singi-sms-login-form__form"
        @data={{this.formData}}
        @onRegisterApi={{this.registerFormApi}}
        @onSubmit={{this.submit}}
        as |form|
      >
        <div class="singi-sms-login-form__phone-field">
          <span class="singi-sms-login-form__label">
            {{i18n "js.singi_sms_login.sign_in.phone_number"}}
          </span>

          <div class="singi-sms-login-form__phone">
            <form.Field
              @name="countryCode"
              @showTitle={{false}}
              @title={{i18n "js.singi_sms_login.sign_in.country_code"}}
              @type="select"
              @validation="required"
              as |field|
            >
              <field.Control
                aria-label={{i18n "js.singi_sms_login.sign_in.country_code"}}
                as |select|
              >
                {{#each this.countryOptions as |option|}}
                  <select.Option
                    @value={{option.value}}
                  >{{option.name}}</select.Option>
                {{/each}}
              </field.Control>
            </form.Field>

            <form.Field
              @format="full"
              @name="phone"
              @showTitle={{false}}
              @title={{i18n "js.singi_sms_login.sign_in.phone_number"}}
              @type="input-tel"
              @validation="required:trim"
              as |field|
            >
              <field.Control
                aria-label={{i18n "js.singi_sms_login.sign_in.phone_number"}}
                autocomplete="tel-national"
                inputmode="numeric"
              />
            </form.Field>
          </div>
        </div>

        <div class="singi-sms-login-form__code">
          <form.Field
            @format="full"
            @name="code"
            @title={{i18n "js.singi_sms_login.sign_in.verification_code"}}
            @type="input"
            @validation="required|length:6,6"
            as |field|
          >
            <div class="singi-sms-login-form__code-control">
              <field.Control
                autocomplete="one-time-code"
                inputmode="numeric"
                maxlength="6"
              />

              <DButton
                class="btn-default singi-sms-login-form__send"
                @action={{this.sendCode}}
                @disabled={{this.sendDisabled}}
                @isLoading={{this.sending}}
              >
                {{#if this.countdown}}
                  {{i18n
                    "js.singi_sms_login.sign_in.resend_in"
                    seconds=this.countdown
                  }}
                {{else}}
                  {{i18n "js.singi_sms_login.sign_in.send_code"}}
                {{/if}}
              </DButton>
            </div>
          </form.Field>
        </div>

        <PluginOutlet
          @name="code-login-email-step-fields"
          @outletArgs={{lazyHash context="login"}}
        />

        <form.Actions>
          {{#if this.isReconnecting}}
            <form.Submit
              class="btn-large btn-primary singi-sms-login-form__submit"
              @disabled={{this.verifying}}
              @label="js.singi_sms_login.connect.submit"
            />
          {{else}}
            <form.Submit
              class="btn-large btn-primary singi-sms-login-form__submit"
              @disabled={{this.verifying}}
              @label="js.singi_sms_login.sign_in.submit"
            />
          {{/if}}
        </form.Actions>
      </Form>

      {{#unless this.isReconnecting}}
        <div class="singi-sms-login-form__footer">
          <LinkTo class="singi-sms-login-form__alt-link" @route="login">
            {{i18n "js.singi_sms_login.sign_in.other_methods"}}
          </LinkTo>
        </div>
      {{/unless}}
    </section>
  </template>
}