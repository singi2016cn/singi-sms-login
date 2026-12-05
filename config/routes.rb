# frozen_string_literal: true

SingiSmsLogin::Engine.routes.draw do
  post "/code" => "codes#create", :as => :code
  post "/verify" => "verifications#create", :as => :verify
  get "/pow/challenge" => "pow#challenge", :as => :pow_challenge
end

Discourse::Application.routes.draw do
  get "/singi-sms-login" => "singi_sms_login/page#show", :as => :singi_sms_login_page

  scope "/admin/plugins/singi-sms-login" do
    get "/deliveries.json" => "singi_sms_login/admin/deliveries#index",
        :as => :singi_sms_login_admin_deliveries,
        :defaults => {
          format: :json,
        }

    get "/deliveries/export" => "singi_sms_login/admin/deliveries#export",
        :as => :singi_sms_login_admin_deliveries_export,
        :defaults => {
          format: :csv,
        }

    delete "/deliveries" => "singi_sms_login/admin/deliveries#destroy",
           :as => :singi_sms_login_admin_deliveries_destroy

    get "/deliveries" => "admin/plugins#index"
  end

  mount ::SingiSmsLogin::Engine, at: "singi-sms-login-api"
end
