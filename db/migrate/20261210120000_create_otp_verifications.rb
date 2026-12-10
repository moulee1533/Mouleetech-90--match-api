class CreateOtpVerifications < ActiveRecord::Migration[7.1]
  def change
    create_table :otp_verifications do |t|
      t.string :phone, null: false
      t.string :purpose, null: false
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :verified_at
      t.datetime :consumed_at
      t.string :token_jti

      t.timestamps
    end

    add_index :otp_verifications, %i[phone purpose created_at]
    add_index :otp_verifications, :token_jti, unique: true
  end
end
