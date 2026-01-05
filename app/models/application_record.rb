# frozen_string_literal: true

class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Include common concerns
  # include PaperTrail if defined?(PaperTrail)  # Optional: for additional auditing

  # Common methods for all models
  
  def self.human_enum_name(enum_name, enum_value)
    I18n.t("activerecord.enums.#{model_name.i18n_key}.#{enum_name}.#{enum_value}", default: enum_value.to_s.humanize)
  end
end
