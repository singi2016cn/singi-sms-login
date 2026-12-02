# frozen_string_literal: true

SingiSmsLogin::Engine.routes.draw do
  post "/code" => "codes#create", :as => :code
  post "/verify" => "verifications#create", :as => :verify
  post "/admin/deliveries/export" => "admin/deliveries#export", :as => :admin_deliveries_export
end

Discourse::Application.routes.draw do
  get "/singi-sms-login" => "singi_sms_login/page#show", :as => :singi_sms_login_page

  scope "/admin/plugins/singi-sms-login" do
    get "/deliveries.json" => "singi_sms_login/admin/deliveries#index",
        :as => :singi_sms_login_admin_deliveries
  end

  get "/admin/plugins/singi-sms-login/deliveries" => "admin/plugins#index",
      :constraints => StaffConstraint.new

  mount ::SingiSmsLogin::Engine, at: "singi-sms-login-api"
end
