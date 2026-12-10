class CreateSupportTickets < ActiveRecord::Migration[7.1]
  def change
    create_table :support_tickets do |t|
      t.references :user, null: false, foreign_key: true
      t.string :category, null: false, default: "issue"
      t.string :subject, null: false
      t.text :message, null: false
      t.string :status, null: false, default: "open"
      t.text :admin_note

      t.timestamps
    end

    add_index :support_tickets, %i[status created_at]
    add_index :support_tickets, :category
  end
end
