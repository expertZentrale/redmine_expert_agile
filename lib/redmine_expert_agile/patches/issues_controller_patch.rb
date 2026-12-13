# Makes the agile fields behave like every other field in Redmine's bulk edit
# form: blank means "leave unchanged", 'none' means "clear the value". Each
# field on its own, so story points and the sprint can be changed together or
# one without touching the other.
#
# UnboundMethod capture rather than prepend + super, for the same reason as
# IssueQueryPatch: RedmineUP's redmine_agile aliases
# IssuesController#parse_params_for_bulk_update, and a prepended `super` gets
# captured into that alias chain, producing infinite recursion.
module RedmineExpertAgile
  module Patches
    module IssuesControllerPatch
      BULK_FIELDS = %w(story_points sprint_id).freeze

      def self.apply!(base = IssuesController)
        return if base.instance_variable_get(:@expert_agile_bulk_edit_patched)

        original = base.instance_method(:parse_params_for_bulk_update)
        visibility = base.private_method_defined?(:parse_params_for_bulk_update) ? :private : :public
        base.send(:define_method, :parse_params_for_bulk_update) do |params|
          attributes = original.bind(self).call(params)
          RedmineExpertAgile::Patches::IssuesControllerPatch.parse_agile_fields(attributes)
        end
        base.send(visibility, :parse_params_for_bulk_update)
        base.instance_variable_set(:@expert_agile_bulk_edit_patched, true)
      end

      def self.parse_agile_fields(attributes)
        key = [:expert_agile_data_attributes, 'expert_agile_data_attributes'].find { |k| attributes.key?(k) }
        return attributes if key.nil?

        nested = attributes[key]
        unless nested.respond_to?(:key?)
          attributes.delete(key)
          return attributes
        end
        nested.keys.each do |field|
          next unless BULK_FIELDS.include?(field.to_s)

          value = nested[field]
          if value.blank?
            # Untouched field: dropped, so a bulk edit of anything else
            # cannot wipe the issues' values.
            nested.delete(field)
          elsif value == 'none'
            nested[field] = nil
          end
        end
        # Nothing left to set: dropped entirely, so no issue gets an agile
        # row written just because the form was submitted.
        attributes.delete(key) if nested.keys.none? { |field| BULK_FIELDS.include?(field.to_s) }
        attributes
      end
    end
  end
end
