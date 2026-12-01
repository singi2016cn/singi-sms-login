# frozen_string_literal: true

SingiSmsLogin::Engine.routes.draw do
  post "/code" => "codes#create", :as => :code
  post "/verify" => "verifications#create", :as => :verify
end

Discourse::Application.routes.draw { mount ::SingiSmsLogin::Engine, at: "singi-sms-login-api" }
