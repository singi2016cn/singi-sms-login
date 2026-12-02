import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { cancel, debounce } from "@ember/runloop";
import eq from "discourse/helpers/eq";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import DButton from "discourse/ui-kit/d-button";
import DConditionalLoadingSpinner from "discourse/ui-kit/d-conditional-loading-spinner";
import DLoadMore from "discourse/ui-kit/d-load-more";
import DTextField from "discourse/ui-kit/d-text-field";
import dFormatDate from "discourse/ui-kit/helpers/d-format-date";
import { i18n } from "discourse-i18n";

const STATUSES = ["success", "failed", "rate_limited", "invalid_phone"];
const PROVIDERS = ["aliyun", "tencent"];

export default class SingiSmsLoginDeliveries extends Component {
  @tracked phone = "";
  @tracked status = "";
  @tracked provider = "";
  @tracked logs = [];
  @tracked cursor = null;
  @tracked hasMore = true;
  @tracked loading = false;

  #timer;

  constructor() {
    super(...arguments);
    this.reload();
  }

  willDestroy() {
    cancel(this.#timer);
    super.willDestroy(...arguments);
  }

  get statuses() {
    return STATUSES.map((value) => ({
      value,
      label: i18n(`singi_sms_login.admin.deliveries.statuses.${value}`),
    }));
  }

  get providers() {
    return PROVIDERS;
  }

  get queryString() {
    const params = new URLSearchParams();
    if (this.phone) {
      params.set("phone", this.phone);
    }
    if (this.status) {
      params.set("status", this.status);
    }
    if (this.provider) {
      params.set("provider", this.provider);
    }
    return params.toString();
  }

  get csvUrl() {
    const query = this.queryString;
    return `/singi-sms-login-api/admin/deliveries/export${query ? `?${query}` : ""}`;
  }

  @action
  updatePhone(value) {
    this.phone = value;
    this.reload();
  }

  @action
  updateStatus(event) {
    this.status = event.target.value;
    this.reload();
  }

  @action
  updateProvider(event) {
    this.provider = event.target.value;
    this.reload();
  }

  @action
  clearFilters() {
    this.phone = "";
    this.status = "";
    this.provider = "";
    this.reload();
  }

  @action
  reload() {
    cancel(this.#timer);
    this.#timer = debounce(this, this.fetchLogs, 250);
  }

  @action
  async fetchLogs(reset = true) {
    if (this.loading) {
      return;
    }

    if (reset) {
      this.logs = [];
      this.cursor = null;
      this.hasMore = true;
    }

    if (!this.hasMore) {
      return;
    }

    this.loading = true;
    const params = new URLSearchParams(this.queryString);
    params.set("limit", "50");
    if (this.cursor) {
      params.set("cursor", String(this.cursor));
    }

    try {
      const result = await ajax(
        `/admin/plugins/singi-sms-login/deliveries.json?${params.toString()}`
      );
      const rows = result.deliveries || [];
      this.logs = reset ? rows : [...this.logs, ...rows];
      this.cursor = result.meta?.next_cursor || null;
      this.hasMore = Boolean(result.meta?.has_more);
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.loading = false;
    }
  }

  @action
  loadMore() {
    return this.fetchLogs(false);
  }

  @action
  async exportCsv() {
    const csrf = document.querySelector('meta[name="csrf-token"]')?.content;

    try {
      const response = await fetch(this.csvUrl, {
        method: "POST",
        headers: {
          "X-CSRF-Token": csrf || "",
        },
      });

      if (!response.ok) {
        popupAjaxError(await response.json().catch(() => ({})));
        return;
      }

      const url = URL.createObjectURL(await response.blob());
      const link = document.createElement("a");
      link.href = url;
      link.download = "singi-sms-login-deliveries.csv";
      document.body.appendChild(link);
      link.click();
      link.remove();
      URL.revokeObjectURL(url);
    } catch (error) {
      popupAjaxError(error);
    }
  }

  <template>
    <section class="singi-sms-login-deliveries">
      <header class="singi-sms-login-deliveries__header">
        <div>
          <h2>{{i18n "singi_sms_login.admin.deliveries.title"}}</h2>
          <p>{{i18n "singi_sms_login.admin.deliveries.description"}}</p>
        </div>
        <DButton
          class="btn-default"
          @action={{this.exportCsv}}
          @icon="file-arrow-down"
          @label="singi_sms_login.admin.deliveries.export"
        />
      </header>

      <div class="singi-sms-login-deliveries__filters">
        <DTextField
          @onChange={{this.updatePhone}}
          @placeholderKey="singi_sms_login.admin.deliveries.search_placeholder"
          @value={{this.phone}}
        />

        <select
          aria-label={{i18n "singi_sms_login.admin.deliveries.status"}}
          class="form-control"
          {{on "change" this.updateStatus}}
        >
          <option value="">{{i18n
              "singi_sms_login.admin.deliveries.all_statuses"
            }}</option>
          {{#each this.statuses as |status|}}
            <option
              selected={{eq this.status status.value}}
              value={{status.value}}
            >
              {{status.label}}
            </option>
          {{/each}}
        </select>

        <select
          aria-label={{i18n "singi_sms_login.admin.deliveries.provider"}}
          class="form-control"
          {{on "change" this.updateProvider}}
        >
          <option value="">{{i18n
              "singi_sms_login.admin.deliveries.all_providers"
            }}</option>
          {{#each this.providers as |provider|}}
            <option selected={{eq this.provider provider}} value={{provider}}>
              {{provider}}
            </option>
          {{/each}}
        </select>

        <DButton
          class="btn-default"
          @action={{this.clearFilters}}
          @label="singi_sms_login.admin.deliveries.clear_filters"
        />
      </div>

      <DLoadMore
        @action={{this.loadMore}}
        @enabled={{this.hasMore}}
        @isLoading={{this.loading}}
      >
        <table class="d-table singi-sms-login-deliveries__table">
          <thead class="d-table__header">
            <tr class="d-table__row">
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.created_at"
                }}</th>
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.phone"
                }}</th>
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.status"
                }}</th>
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.provider"
                }}</th>
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.ip_address"
                }}</th>
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.user_id"
                }}</th>
              <th class="d-table__header-cell">{{i18n
                  "singi_sms_login.admin.deliveries.error_message"
                }}</th>
            </tr>
          </thead>
          <tbody class="d-table__body">
            {{#if this.logs.length}}
              {{#each this.logs as |delivery|}}
                <tr class="d-table__row">
                  <td class="d-table__cell">{{dFormatDate
                      delivery.created_at
                    }}</td>
                  <td class="d-table__cell">{{delivery.phone}}</td>
                  <td class="d-table__cell">{{delivery.status}}</td>
                  <td class="d-table__cell">{{delivery.provider}}</td>
                  <td class="d-table__cell">{{delivery.ip_address}}</td>
                  <td class="d-table__cell">{{delivery.user_id}}</td>
                  <td class="d-table__cell">{{delivery.error_message}}</td>
                </tr>
              {{/each}}
            {{else}}
              {{#unless this.loading}}
                <tr class="d-table__row">
                  <td class="d-table__cell" colspan="7">
                    {{i18n "singi_sms_login.admin.deliveries.empty"}}
                  </td>
                </tr>
              {{/unless}}
            {{/if}}
          </tbody>
        </table>
      </DLoadMore>

      <DConditionalLoadingSpinner @condition={{this.loading}} />
    </section>
  </template>
}
