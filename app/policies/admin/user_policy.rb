# frozen_string_literal: true

module Admin
  class UserPolicy < ::UserPolicy
    class Scope < ::UserPolicy::Scope
      def resolve
        if user.admin?
          scope.all
        else
          # Fallback to standard policy scope logic
          super
        end
      end
    end
  end
end
