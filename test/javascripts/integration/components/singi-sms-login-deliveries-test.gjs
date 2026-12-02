import { render, settled } from "@ember/test-helpers";
import { module, test } from "qunit";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import pretender, { response } from "discourse/tests/helpers/create-pretender";
import stubIntersectionObserver from "discourse/tests/helpers/stub-intersection-observer";
import { enableLoadMoreObserver } from "discourse/ui-kit/d-load-more";
import SingiSmsLoginDeliveries from "discourse/plugins/singi-sms-login/admin/components/singi-sms-login-deliveries";

const ENDPOINT = "/admin/plugins/singi-sms-login/deliveries.json";

function delivery(overrides = {}) {
  return {
    id: 1,
    created_at: "2026-12-02T10:00:00.000Z",
    masked_phone: "+8613*****8000",
    country_code: "86",
    provider: "aliyun",
    status: "success",
    error_message: null,
    ip_address: "203.0.113.10",
    user_id: 7,
    ...overrides,
  };
}

module("Integration | Component | SingiSmsLoginDeliveries", function (hooks) {
  setupRenderingTest(hooks);

  hooks.beforeEach(function () {
    enableLoadMoreObserver();
    this.requests = [];
    this.observations = stubIntersectionObserver();
    this.payload = {
      deliveries: [delivery()],
      meta: { has_more: false, next_cursor: null },
    };

    pretender.get(ENDPOINT, (request) => {
      this.requests.push(request.queryParams);
      return response(this.payload);
    });
  });

  test("renders the delivery log table", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert
      .dom(".singi-sms-login-deliveries")
      .exists("the delivery log section is rendered");
    assert
      .dom(".d-page-subheader__title")
      .hasText("Verification code delivery logs");
    assert
      .dom(".singi-sms-login-deliveries__table tbody tr")
      .exists({ count: 1 }, "one delivery is rendered");
    assert
      .dom(".singi-sms-login-deliveries__table tbody tr td:nth-child(2)")
      .hasText("+8613*****8000", "the phone number is masked");
    assert
      .dom(".singi-sms-login-deliveries__status.--success")
      .hasText("Success");
  });

  test("requests the first page with the default limit", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert.deepEqual(
      this.requests[0],
      { limit: "50" },
      "the default page request has no filters"
    );
  });

  test("renders the empty state", async function (assert) {
    this.payload = {
      deliveries: [],
      meta: { has_more: false, next_cursor: null },
    };

    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert
      .dom(".singi-sms-login-deliveries .empty-state__title")
      .hasText("No delivery logs found.");
  });

  test("appends the next page when loading more", async function (assert) {
    this.payload = {
      deliveries: [delivery({ id: 2 })],
      meta: { has_more: true, next_cursor: 2 },
    };

    await render(<template><SingiSmsLoginDeliveries /></template>);

    this.payload = {
      deliveries: [delivery({ id: 1, masked_phone: "+8613*****1111" })],
      meta: { has_more: false, next_cursor: null },
    };

    const sentinel = this.observations.find((observation) =>
      observation.element.classList.contains("load-more-sentinel")
    );
    await sentinel?.trigger();
    await settled();

    assert.strictEqual(this.requests.length, 2, "a second request is made");
    assert.deepEqual(
      this.requests.at(-1),
      { limit: "50", cursor: "2" },
      "the next request uses the cursor"
    );
    assert
      .dom(".singi-sms-login-deliveries__table tbody tr")
      .exists({ count: 2 }, "the second page is appended");
  });
});
