import { withPluginApi } from "discourse/lib/plugin-api";

const PLUGIN_ID = "singi-sms-login";

export default {
  name: "singi-sms-login-admin-nav",
  initialize(container) {
    const currentUser = container.lookup("service:current-user");
    if (!currentUser?.admin) {
      return;
    }

    withPluginApi((api) => {
      api.setAdminPluginIcon(PLUGIN_ID, "mobile-screen-button");
      api.addAdminPluginConfigurationNav(PLUGIN_ID, [
        {
          label: "singi_sms_login.admin.nav.deliveries",
          route: "adminPlugins.show.singi-sms-login-deliveries",
          description: "singi_sms_login.admin.deliveries.description",
        },
      ]);
    });
  },
};
