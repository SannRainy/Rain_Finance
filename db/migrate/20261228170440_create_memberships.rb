class CreateMemberships < ActiveRecord::Migration[8.1]
  def change
    create_table :memberships do |t|
      t.references :account, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :role, null: false, default: "staff"

      t.timestamps
    end

    add_index :memberships, %i[account_id user_id], unique: true
    add_check_constraint :memberships, "role IN ('owner', 'finance', 'staff')", name: "memberships_role_check"
  end
end
