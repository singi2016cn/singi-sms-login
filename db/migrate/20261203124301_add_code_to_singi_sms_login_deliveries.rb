# frozen_string_literal: true
class AddCodeToSingiSmsLoginDeliveries < ActiveRecord::Migration[8.1]
  def change
    add_column :singi_sms_login_deliveries, :code, :string
  end
end
