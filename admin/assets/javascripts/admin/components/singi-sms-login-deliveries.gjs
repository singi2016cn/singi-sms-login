import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import discourseDebounce from "discourse/lib/debounce";
import { INPUT_DELAY } from "discourse/lib/environment";
import DiscourseURL from "discourse/lib/url";
import DConditionalLoadingSpinner from "discourse/ui-kit/d-conditional-loading-spinner";
import DCopyButton from "discourse/ui-kit/d-copy-button";
import DDateTimeInputRange from "discourse/ui-kit/d-date-time-input-range";
import DEmptyState from "discourse/ui-kit/d-empty-state";
import DFilterControls from "discourse/ui-kit/d-filter-controls";
import DLoadMore from "discourse/ui-kit/d-load-more";
import DPageSubheader from "discourse/ui-kit/d-page-subheader";
import dFormatDate from "discourse/ui-kit/helpers/d-format-date";
import { i18n } from "discourse-i18n";

const ALL = "all";
const STATUSES = [
  "success",
  "failed",
  "rate_limited",
  "invalid_phone",
  "captcha_failed",
];
const PROVIDERS = ["aliyun", "tencent", "test"];
const PAGE_SIZE = 50;
const MAX_SEARCH_LENGTH = 30;

export default class SingiSmsLoginDeliveries extends Component {
  @service dialog;
  @service toasts;

  @tracked logs = [];
  @tracked meta = {};
  @tracked loading = false;
  @tracked loadingMore = false;
  @tracked clearing = false;
  @tracked searchText = "";
  @tracked selectedStatus = ALL;
  @tracked selectedProvider = ALL;
  @tracked startDate = null;
  @tracked endDate = null;

  #requestId = 0;

  constructor() {
    super(...arguments);
    this.refresh();
  }

  get statusOptions() {
    return [
      {
        value: ALL,
        label: i18n("singi_sms_login.admin.deliveries.all_statuses"),
      },
      ...STATUSES.map((value) => ({
        value,
        label: i18n(`singi_sms_login.admin.deliveries.statuses.${value}`),
      })),
    ];
  }

  get providerOptions() {
    return [
      {
        value: ALL,
        label: i18n("singi_sms_login.admin.deliveries.all_providers"),
      },
      ...PROVIDERS.map((value) => ({
        value,
        label: i18n(`singi_sms_login.admin.deliveries.providers.${value}`),
      })),
    ];
  }

  get dropdownOptions() {
    return {
      status: this.statusOptions,
      provider: this.providerOptions,
    };
  }

  get dropdownValues() {
    return {
      status: this.selectedStatus,
      provider: this.selectedProvider,
    };
  }

  get defaultDropdownValues() {
    return {
      status: ALL,
      provider: ALL,
    };
  }

  get hasFilters() {
    return Boolean(
      this.searchText ||
      this.selectedStatus !== ALL ||
      this.selectedProvider !== ALL ||
      this.startDate ||
      this.endDate
    );
  }

  get hasDateFilter() {
    return Boolean(this.startDate || this.endDate);
  }

  get emptyTitle() {
    return i18n(
      this.hasFilters
        ? "singi_sms_login.admin.deliveries.no_results"
        : "singi_sms_login.admin.deliveries.empty"
    );
  }

  get requestParams() {
    const params = {};

    if (this.searchText) {
      params.phone = this.searchText;
    }
    if (this.selectedStatus !== ALL) {
      params.status = this.selectedStatus;
    }
    if (this.selectedProvider !== ALL) {
      params.provider = this.selectedProvider;
    }
    if (this.startDate) {
      params.start_date = moment(this.startDate).format("YYYY-MM-DD");
    }
    if (this.endDate) {
      params.end_date = moment(this.endDate).format("YYYY-MM-DD");
    }

    return params;
  }

  get csvUrl() {
    const params = new URLSearchParams(this.requestParams);
    const query = params.toString();
    return `/admin/plugins/singi-sms-login/deliveries/export${query ? `?${query}` : ""}`;
  }

  statusLabel(status) {
    return i18n(`singi_sms_login.admin.deliveries.statuses.${status}`);
  }

  providerLabel(provider) {
    return i18n(`singi_sms_login.admin.deliveries.providers.${provider}`);
  }

  @action
  onTextFilterChange(event) {
    this.searchText = (event.target.value || "")
      .trim()
      .slice(0, MAX_SEARCH_LENGTH);
    discourseDebounce(this, this.refresh, INPUT_DELAY);
  }

  @action
  onDropdownFilterChange(key, value) {
    if (key === "status") {
      this.selectedStatus = value || ALL;
    } else if (key === "provider") {
      this.selectedProvider = value || ALL;
    }

    this.refresh();
  }

  @action
  changeDateRange(range) {
    this.startDate = range.from || null;
    this.endDate = range.to || null;
    this.refresh();
  }

  @action
  clearFilters() {
    this.searchText = "";
    this.selectedStatus = ALL;
    this.selectedProvider = ALL;
    this.startDate = null;
    this.endDate = null;

    return this.refresh();
  }

  @action
  async refresh() {
    const requestId = ++this.#requestId;
    this.loading = true;
    this.loadingMore = false;

    try {
      const result = await this.#fetchDeliveries();
      if (requestId !== this.#requestId || this.isDestroying) {
        return;
      }

      this.logs = result.deliveries || [];
      this.meta = result.meta || {};
    } catch (error) {
      if (requestId === this.#requestId && !this.isDestroying) {
        popupAjaxError(error);
      }
    } finally {
      if (requestId === this.#requestId && !this.isDestroying) {
        this.loading = false;
      }
    }
  }

  @action
  async loadMore() {
    if (!this.meta.has_more || this.loadingMore) {
      return;
    }

    const requestId = this.#requestId;
    const cursor = this.meta.next_cursor;
    this.loadingMore = true;

    try {
      const result = await this.#fetchDeliveries(cursor);
      if (
        requestId !== this.#requestId ||
        cursor !== this.meta.next_cursor ||
        this.isDestroying
      ) {
        return;
      }

      this.logs = [...this.logs, ...(result.deliveries || [])];
      this.meta = result.meta || {};
    } catch (error) {
      if (requestId === this.#requestId && !this.isDestroying) {
        popupAjaxError(error);
      }
    } finally {
      if (requestId === this.#requestId && !this.isDestroying) {
        this.loadingMore = false;
      }
    }
  }

  @action
  exportCsv() {
    DiscourseURL.redirectTo(this.csvUrl);
  }

  @action
  clearLogs() {
    this.dialog.deleteConfirm({
      message: i18n("singi_sms_login.admin.deliveries.clear_confirm"),
      didConfirm: async () => {
        this.clearing = true;
        try {
          const result = await ajax(
            "/admin/plugins/singi-sms-login/deliveries",
            {
              type: "DELETE",
            }
          );
          this.toasts.success({
            data: {
              message: i18n("singi_sms_login.admin.deliveries.clear_success", {
                count: result.deleted,
              }),
            },
          });
          await this.refresh();
        } catch (error) {
          popupAjaxError(error);
        } finally {
          this.clearing = false;
        }
      },
    });
  }

  async #fetchDeliveries(cursor) {
    const params = new URLSearchParams(this.requestParams);
    params.set("limit", PAGE_SIZE);
    if (cursor) {
      params.set("cursor", String(cursor));
    }

    return ajax(
      `/admin/plugins/singi-sms-login/deliveries.json?${params.toString()}`
    );
  }

  <template>
    <section class="singi-sms-login-deliveries">
      <DPageSubheader
        @descriptionLabel={{i18n
          "singi_sms_login.admin.deliveries.description"
        }}
        @titleLabel={{i18n "singi_sms_login.admin.deliveries.title"}}
      >
        <:actions as |actions|>
          <actions.Danger
            @action={{this.clearLogs}}
            @disabled={{this.clearing}}
            @icon="trash-can"
            @label="singi_sms_login.admin.deliveries.clear"
          />
          <actions.Default
            @action={{this.exportCsv}}
            @icon="download"
            @label="singi_sms_login.admin.deliveries.export"
          />
        </:actions>
      </DPageSubheader>

      <DFilterControls
        @additionalFiltersActive={{this.hasDateFilter}}
        @defaultDropdownValue={{this.defaultDropdownValues}}
        @dropdownOptions={{this.dropdownOptions}}
        @dropdownValue={{this.dropdownValues}}
        @initialTextFilter={{this.searchText}}
        @inputPlaceholder={{i18n
          "singi_sms_login.admin.deliveries.search_placeholder"
        }}
        @loading={{this.loading}}
        @onDropdownFilterChange={{this.onDropdownFilterChange}}
        @onResetFilters={{this.clearFilters}}
        @onTextFilterChange={{this.onTextFilterChange}}
        @showNoResults={{false}}
      >
        <:additionalFilters>
          <DDateTimeInputRange
            @clearable={{true}}
            @from={{this.startDate}}
            @onChange={{this.changeDateRange}}
            @showFromTime={{false}}
            @showToTime={{false}}
            @to={{this.endDate}}
          />
        </:additionalFilters>
      </DFilterControls>

      <DConditionalLoadingSpinner @condition={{this.loading}}>
        {{#if this.logs.length}}
          <DLoadMore
            @action={{this.loadMore}}
            @enabled={{this.meta.has_more}}
            @isLoading={{this.loadingMore}}
          >
            <table class="d-table singi-sms-login-deliveries__table">
              <caption class="sr-only">{{i18n
                  "singi_sms_login.admin.deliveries.table_caption"
                }}</caption>
              <thead class="d-table__header">
                <tr class="d-table__row">
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.created_at"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.phone"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.code"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.status"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.provider"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.ip_address"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.user_id"
                    }}</th>
                  <th class="d-table__header-cell" scope="col">{{i18n
                      "singi_sms_login.admin.deliveries.error_message"
                    }}</th>
                </tr>
              </thead>
              <tbody class="d-table__body">
                {{#each this.logs as |delivery|}}
                  <tr class="d-table__row">
                    <td class="d-table__cell --time">{{dFormatDate
                        delivery.created_at
                      }}</td>
                    <td class="d-table__cell --phone">
                      <span class="singi-sms-login-deliveries__cell-inner">
                        {{delivery.phone}}
                        <DCopyButton
                          @ariaLabel="Copy phone number"
                          @copyClass="singi-sms-login-deliveries__copy-btn"
                          @value={{delivery.phone}}
                        />
                      </span>
                    </td>
                    <td class="d-table__cell --code">
                      {{#if delivery.display_code}}
                        <span class="singi-sms-login-deliveries__cell-inner">
                          {{delivery.display_code}}
                          <DCopyButton
                            @ariaLabel="Copy verification code"
                            @copyClass="singi-sms-login-deliveries__copy-btn"
                            @value={{delivery.display_code}}
                          />
                        </span>
                      {{/if}}
                    </td>
                    <td class="d-table__cell --status">
                      <span
                        class="singi-sms-login-deliveries__status --{{delivery.status}}"
                      >{{this.statusLabel delivery.status}}</span>
                    </td>
                    <td class="d-table__cell --provider">{{this.providerLabel
                        delivery.provider
                      }}</td>
                    <td class="d-table__cell --ip">{{delivery.ip_address}}</td>
                    <td class="d-table__cell --user">{{delivery.user_id}}</td>
                    <td
                      class="d-table__cell --error"
                    >{{delivery.error_message}}</td>
                  </tr>
                {{/each}}
              </tbody>
            </table>
          </DLoadMore>
        {{else}}
          <DEmptyState @icon="inbox" @title={{this.emptyTitle}} />
        {{/if}}
      </DConditionalLoadingSpinner>
    </section>
  </template>
}
