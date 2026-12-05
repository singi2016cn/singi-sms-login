import {
  click,
  fillIn,
  render,
  select,
  settled,
  waitUntil,
} from "@ember/test-helpers";
import { module, test } from "qunit";
import sinon from "sinon";
import DiscourseURL from "discourse/lib/url";
import { setupRenderingTest } from "discourse/tests/helpers/component-test";
import pretender, { response } from "discourse/tests/helpers/create-pretender";
import stubIntersectionObserver from "discourse/tests/helpers/stub-intersection-observer";
import { enableLoadMoreObserver } from "discourse/ui-kit/d-load-more";
import SingiSmsLoginDeliveries from "discourse/plugins/singi-sms-login/admin/components/singi-sms-login-deliveries";

const ENDPOINT = "/admin/plugins/singi-sms-login/deliveries.json";
const DELETE_ENDPOINT = "/admin/plugins/singi-sms-login/deliveries";
const EXPORT_ENDPOINT = "/admin/plugins/singi-sms-login/deliveries/export";

function delivery(overrides = {}) {
  return {
    id: 1,
    created_at: "2026-12-02T10:00:00.000Z",
    phone: "+8613800138000",
    country_code: "86",
    provider: "aliyun",
    status: "success",
    display_code: "123456",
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
      this.requests.push({
        path: request.path,
        queryParams: request.queryParams,
      });
      return response(this.payload);
    });

    pretender.delete(DELETE_ENDPOINT, () => {
      this.deletedCalled = true;
      return response({ deleted: this.deletedCount ?? 42 });
    });

    pretender.get(new RegExp(`^${EXPORT_ENDPOINT}`), (request) => {
      this.exportRequests = this.exportRequests ?? [];
      this.exportRequests.push(request.queryParams);
      return response("");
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
      .includesText("+8613800138000", "the phone number is displayed in full");
    assert
      .dom(".singi-sms-login-deliveries__status.--success")
      .hasText("Success");
  });

  test("requests the first page with the default limit", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert.deepEqual(
      this.requests[0].queryParams,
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
      deliveries: [delivery({ id: 1, phone: "+8613800138001" })],
      meta: { has_more: false, next_cursor: null },
    };

    const sentinel = this.observations.find((observation) =>
      observation.element.classList.contains("load-more-sentinel")
    );
    await sentinel?.trigger();
    await settled();

    assert.strictEqual(this.requests.length, 2, "a second request is made");
    assert.deepEqual(
      this.requests.at(-1).queryParams,
      { limit: "50", cursor: "2" },
      "the next request uses the cursor"
    );
    assert
      .dom(".singi-sms-login-deliveries__table tbody tr")
      .exists({ count: 2 }, "the second page is appended");
  });

  test("phone search filter sends the phone param", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    await fillIn(".d-filter-controls__input", "13800138000");

    await waitUntil(
      () =>
        this.requests.length >= 2 &&
        this.requests.at(-1).queryParams?.phone === "13800138000",
      { timeout: 5000 }
    );

    assert.deepEqual(
      this.requests.at(-1).queryParams,
      { limit: "50", phone: "13800138000" },
      "phone filter is included in the request"
    );
  });

  test("phone search is trimmed and capped at 30 characters", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    const longInput = "1".repeat(50);
    await fillIn(".d-filter-controls__input", `  ${longInput}  `);

    await waitUntil(() => this.requests.length >= 2, { timeout: 5000 });

    const lastPhone = this.requests.at(-1).queryParams?.phone ?? "";
    assert.strictEqual(
      lastPhone.length,
      30,
      "phone search is capped at 30 characters"
    );
    const isTrimmed = !lastPhone.startsWith(" ") && !lastPhone.endsWith(" ");
    assert.true(isTrimmed, "phone search is trimmed");
  });

  test("status dropdown filter sends the status param", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    await select(".d-filter-controls__dropdown--status", "failed");
    await settled();

    assert.deepEqual(
      this.requests.at(-1).queryParams,
      { limit: "50", status: "failed" },
      "status filter is included in the request"
    );
  });

  test("provider dropdown filter sends the provider param", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    await select(".d-filter-controls__dropdown--provider", "tencent");
    await settled();

    assert.deepEqual(
      this.requests.at(-1).queryParams,
      { limit: "50", provider: "tencent" },
      "provider filter is included in the request"
    );
  });

  test("combines phone, status, and provider filters", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    await select(".d-filter-controls__dropdown--status", "rate_limited");
    await settled();

    await select(".d-filter-controls__dropdown--provider", "aliyun");
    await settled();

    await fillIn(".d-filter-controls__input", "139");

    await waitUntil(
      () =>
        this.requests.at(-1).queryParams?.phone === "139" &&
        this.requests.at(-1).queryParams?.status === "rate_limited" &&
        this.requests.at(-1).queryParams?.provider === "aliyun",
      { timeout: 5000 }
    );

    assert.deepEqual(
      this.requests.at(-1).queryParams,
      {
        limit: "50",
        phone: "139",
        status: "rate_limited",
        provider: "aliyun",
      },
      "all three filters are combined in the request"
    );
  });

  test("reset filters button clears all active filters", async function (assert) {
    await render(<template><SingiSmsLoginDeliveries /></template>);

    await select(".d-filter-controls__dropdown--status", "failed");
    await settled();
    await select(".d-filter-controls__dropdown--provider", "test");
    await settled();
    await fillIn(".d-filter-controls__input", "13800138000");

    await waitUntil(() => this.requests.length >= 4, { timeout: 5000 });

    this.requests = [];
    await click(".d-filter-controls__reset");

    assert.deepEqual(
      this.requests.at(-1).queryParams,
      { limit: "50" },
      "no filters remain after reset"
    );
  });

  test("shows 'no results' empty title when filters are active but nothing matches", async function (assert) {
    this.payload = {
      deliveries: [delivery({ status: "failed" })],
      meta: { has_more: false, next_cursor: null },
    };

    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert
      .dom(".singi-sms-login-deliveries__status.--failed")
      .exists("failed status badge renders with the correct class");

    this.payload = {
      deliveries: [],
      meta: { has_more: false, next_cursor: null },
    };

    await select(".d-filter-controls__dropdown--status", "success");
    await settled();

    assert
      .dom(".singi-sms-login-deliveries .empty-state__title")
      .hasText(
        "No delivery logs match these filters.",
        "empty state mentions filters when active filters match nothing"
      );
  });

  test("each phone and code cell has a copy button", async function (assert) {
    this.payload = {
      deliveries: [
        delivery({ id: 1, display_code: "123456" }),
        delivery({ id: 2, phone: "+85291234567", display_code: null }),
      ],
      meta: { has_more: false, next_cursor: null },
    };

    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert
      .dom(".singi-sms-login-deliveries__copy-btn")
      .exists({ count: 3 }, "copy buttons exist for two phones and one code");

    assert
      .dom(
        ".singi-sms-login-deliveries__table tbody tr:nth-child(2) td:nth-child(3)"
      )
      .hasText("", "a null display_code renders nothing in the code cell");
  });

  test("status column renders every known status label and CSS modifier", async function (assert) {
    this.payload = {
      deliveries: [
        delivery({ id: 1, status: "success" }),
        delivery({ id: 2, status: "failed" }),
        delivery({ id: 3, status: "rate_limited" }),
        delivery({ id: 4, status: "invalid_phone" }),
        delivery({ id: 5, status: "captcha_failed" }),
      ],
      meta: { has_more: false, next_cursor: null },
    };

    await render(<template><SingiSmsLoginDeliveries /></template>);

    const statuses = [
      { mod: "--success", text: "Success" },
      { mod: "--failed", text: "Failed" },
      { mod: "--rate_limited", text: "Rate limited" },
      { mod: "--invalid_phone", text: "Invalid phone" },
      { mod: "--captcha_failed", text: "Captcha failed" },
    ];

    for (const { mod, text } of statuses) {
      assert
        .dom(`.singi-sms-login-deliveries__status.${mod}`)
        .hasText(text, `${mod} renders with label "${text}"`);
    }
  });

  test("provider column renders every known provider label", async function (assert) {
    this.payload = {
      deliveries: [
        delivery({ id: 1, provider: "aliyun" }),
        delivery({ id: 2, provider: "tencent" }),
        delivery({ id: 3, provider: "test" }),
      ],
      meta: { has_more: false, next_cursor: null },
    };

    await render(<template><SingiSmsLoginDeliveries /></template>);

    assert
      .dom(
        ".singi-sms-login-deliveries__table tbody tr:nth-child(1) td:nth-child(5)"
      )
      .hasText("Aliyun");
    assert
      .dom(
        ".singi-sms-login-deliveries__table tbody tr:nth-child(2) td:nth-child(5)"
      )
      .hasText("Tencent Cloud");
    assert
      .dom(
        ".singi-sms-login-deliveries__table tbody tr:nth-child(3) td:nth-child(5)"
      )
      .hasText("Test (local)");
  });

  test("clear all button triggers delete confirmation and then refreshes", async function (assert) {
    let confirmOptions = null;
    const dialog = this.owner.lookup("service:dialog");
    const originalDeleteConfirm = dialog.deleteConfirm;
    dialog.deleteConfirm = (opts) => {
      confirmOptions = opts;
      opts.didConfirm();
    };

    try {
      await render(<template><SingiSmsLoginDeliveries /></template>);

      this.deletedCount = 5;
      this.payload = {
        deliveries: [],
        meta: { has_more: false, next_cursor: null },
      };

      this.requests = [];
      await click(".d-page-action-button.btn-danger");

      assert.true(
        Boolean(confirmOptions),
        "delete confirm dialog is requested"
      );
      assert.true(
        confirmOptions.message.includes("delete all delivery logs"),
        "the confirm message describes the destructive action"
      );
      assert.true(
        this.deletedCalled,
        "DELETE request is issued after confirmation"
      );

      const toastService = this.owner.lookup("service:toasts");
      const lastToast =
        toastService.activeToasts?.[toastService.activeToasts.length - 1];
      assert.true(Boolean(lastToast), "a success toast is shown");
      assert.true(
        lastToast?.options?.data?.message?.includes("5 delivery log(s)"),
        "toast reports the number of deleted rows"
      );
    } finally {
      dialog.deleteConfirm = originalDeleteConfirm;
    }
  });

  test("export button builds the correct CSV URL and navigates to it", async function (assert) {
    const redirect = sinon.stub(DiscourseURL, "redirectTo");

    try {
      await render(<template><SingiSmsLoginDeliveries /></template>);
      await select(".d-filter-controls__dropdown--status", "success");

      await click(".d-page-action-button.btn-default");

      const redirectedUrl = redirect.firstCall?.args?.[0] ?? "";
      assert.true(
        redirectedUrl.startsWith(
          "/admin/plugins/singi-sms-login/deliveries/export"
        ),
        "navigates to the export endpoint"
      );
      assert.true(
        redirectedUrl.includes("status=success"),
        "export URL carries the current status filter"
      );
    } finally {
      redirect.restore();
    }
  });
});
