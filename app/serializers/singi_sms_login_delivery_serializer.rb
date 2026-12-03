# frozen_string_literal: true

class SingiSmsLoginDeliverySerializer < ApplicationSerializer
  attributes :id,
             :masked_phone,
             :country_code,
             :provider,
             :status,
             :error_message,
             :ip_address,
             :user_id,
             :created_at,
             :display_code
end