# frozen_string_literal: true

SingiSmsLogin::Engine.routes.draw do
  get "/" => "sign_in#show", :as => :sign_in
  post "/code" => "codes#create", :as => :code
  post "/verify" => "verifications#create", :as => :verify
end

Discourse::Application.routes.draw { mount ::SingiSmsLogin::Engine, at: "singi-sms-login" }
