# frozen_string_literal: true

SingiSmsLogin::Engine.routes.draw do
  get "/examples" => "examples#index"
  # define routes here
end

Discourse::Application.routes.draw { mount ::SingiSmsLogin::Engine, at: "singi-sms-login" }
