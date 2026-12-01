# frozen_string_literal: true

class CreateSingiSmsLoginCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :singi_sms_login_codes do |t|
      t.string :phone, null: false
      t.string :code_hash, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :expires_at, null: false
      t.datetime :consumed_at
      t.timestamps
    end

    add_index :singi_sms_login_codes, :phone
    add_index :singi_sms_login_codes, :expires_at
    add_index :singi_sms_login_codes, :consumed_at
  end
end
