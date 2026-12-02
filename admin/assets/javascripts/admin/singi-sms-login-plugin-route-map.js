export default {
  resource: "admin.adminPlugins.show",
  path: "/plugins",
  map() {
    this.route("singi-sms-login-deliveries", { path: "deliveries" });
  },
};
