# frozen_string_literal: true

class CreateSkTemplates < ActiveRecord::Migration[8.0]
  def change
    create_table :sk_templates do |t|
      t.string :name, null: false, comment: 'Template name'
      t.integer :template_type, null: false, default: 0, comment: '0=dpp_template, 1=dpw_template'
      t.string :province_code, comment: 'Province code for DPW templates, null for DPP'
      t.text :template_content, comment: 'HTML template content'
      t.boolean :is_active, default: true, null: false

      t.timestamps
    end

    add_index :sk_templates, :template_type
    add_index :sk_templates, %i[template_type province_code], unique: true
    add_index :sk_templates, :is_active
  end
end
