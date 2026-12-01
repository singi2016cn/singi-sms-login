# frozen_string_literal: true

SingiSmsLogin::Engine.routes.draw do
  post "/code" => "codes#create", :as => :code
  post "/verify" => "verifications#create", :as => :verify
end

Discourse::Application.routes.draw do
  get "/singi-sms-login" => "singi_sms_login/page#show", :as => :singi_sms_login_page
  mount ::SingiSmsLogin::Engine, at: "singi-sms-login-api"
end
