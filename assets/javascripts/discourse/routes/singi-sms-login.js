import { service } from "@ember/service";
import DiscourseRoute from "discourse/routes/discourse";

export default class SingiSmsLoginRoute extends DiscourseRoute {
  @service router;
  @service siteSettings;

  #previousHeader;
  #previousSidebar;

  beforeModel() {
    if (!this.siteSettings.singi_sms_login_enabled) {
      this.router.transitionTo("login");
    }
  }

  activate() {
    const application = this.controllerFor("application");
    this.#previousHeader = application.showSiteHeader;
    this.#previousSidebar = application.sidebarDisabledRouteOverride;
    application.setProperties({
      showSiteHeader: false,
      sidebarDisabledRouteOverride: true,
    });
  }

  deactivate() {
    this.controllerFor("application").setProperties({
      showSiteHeader: this.#previousHeader,
      sidebarDisabledRouteOverride: this.#previousSidebar,
    });
  }
}
