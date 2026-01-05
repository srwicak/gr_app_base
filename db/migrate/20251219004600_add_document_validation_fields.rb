# frozen_string_literal: true

class AddDocumentValidationFields < ActiveRecord::Migration[8.0]
  def change
    # Add validation tracking to documents
    add_column :documents, :validated_by_id, :bigint, comment: 'User who validated this document'
    add_column :documents, :validated_at, :datetime, comment: 'When document was validated'
    add_column :documents, :validation_notes, :text, comment: 'Notes from validator'
    add_column :documents, :is_manually_validated, :boolean, default: false, null: false,
                                                             comment: 'Manual validation flag'

    add_index :documents, :validated_by_id
    add_index :documents, :is_manually_validated
    add_foreign_key :documents, :users, column: :validated_by_id

    # Add stats fields to unit_statistics
    add_column :unit_statistics, :validated_documents, :integer, default: 0, null: false,
                                                                 comment: 'Count of validated documents'
    add_column :unit_statistics, :total_sk_generated, :integer, default: 0, null: false,
                                                                comment: 'Count of SK documents generated'
  end
end
