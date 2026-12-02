# frozen_string_literal: true

class CreateSingiSmsLoginDeliveries < ActiveRecord::Migration[8.1]
  def change
    create_table :singi_sms_login_deliveries do |t|
      t.string :phone, null: false
      t.string :country_code, null: false
      t.string :provider, null: false
      t.string :status, null: false
      t.text :error_message
      t.string :ip_address
      t.integer :user_id
      t.datetime :created_at, null: false
      t.datetime :updated_at, null: false
    end

    add_index :singi_sms_login_deliveries, :created_at
    add_index :singi_sms_login_deliveries, :phone
    add_index :singi_sms_login_deliveries, :status
    add_index :singi_sms_login_deliveries, :provider
    add_index :singi_sms_login_deliveries, %i[status created_at]
  end
end
