# View hooks. Redmine's own hook points only — no Deface.
#
# Every partial rendered from here emits markup only. Nothing injects a
# <script> tag: behaviour lives in the static assets and reads its data from a
# JSON island, so the plugin stays usable under a `script-src 'self'` policy.
module RedmineExpertAgile
  class Hooks < Redmine::Hook::ViewListener
    # Story point and sprint fields on the issue create/edit form, and the
    # epic picker.
    def view_issues_form_details_bottom(context = {})
      issue = context[:issue]
      out = ''.html_safe
      caller = context[:hook_caller]

      if story_points_visible?(issue)
        out << caller.send(:render, :partial => 'issues/expert_agile_story_points_form',
                                    :locals => { :f => context[:form], :issue => issue })
      end
      if sprint_visible?(issue)
        out << caller.send(:render, :partial => 'issues/expert_agile_sprint_form',
                                    :locals => { :f => context[:form], :issue => issue })
      end
      # Rendered wherever epics are on, picker or not: the partial also
      # brings the picker's assets, and core redraws the form without
      # reloading the page when the tracker or the project changes, which
      # can turn the picker on.
      if RedmineExpertAgile::Epics.enabled?
        out << caller.send(:render, :partial => 'issues/expert_agile_epic_picker',
                                    :locals => { :data => RedmineExpertAgile::EpicPicker.data(issue) })
      end
      out
    end

    # Renders the sprint id stored in a journal detail as the sprint's name.
    #
    # Only a sprint the reader could see anyway is named; any other stays a
    # bare id. A journal can carry a sprint the issue's project was never meant
    # to plan into (written before that was validated), and naming it here
    # would hand the sprint names of every project in the instance to anyone
    # able to read the issue.
    def helper_issues_show_detail_after_setting(context = {})
      detail = context[:detail]
      return unless detail && detail.prop_key == 'expert_agile_sprint_id'
      # A notification mail renders the same detail objects for its HTML and
      # its text part. The second pass would look the already substituted name
      # up as an id — and "12 Sprint" casts to 12.
      return if detail.instance_variable_get(:@expert_agile_labelled)

      context[:detail].instance_variable_set(:@expert_agile_labelled, true)
      issue = detail.journal && detail.journal.journalized
      %i(old_value value).each do |field|
        id = detail.send(field)
        next if id.blank?

        sprint = nameable_sprint(id, issue)
        detail.send("#{field}=", sprint ? sprint.name : id)
      end
      nil
    end

    # Story points and the sprint in the issue attribute table, and an epic's
    # progress with a link to add an issue under it.
    def view_issues_show_details_bottom(context = {})
      issue = context[:issue]
      caller = context[:hook_caller]
      out = ''.html_safe
      if story_points_visible?(issue) && issue.story_points.present?
        out << caller.send(:render, :partial => 'issues/expert_agile_story_points',
                                    :locals => { :issue => issue })
      end
      if (sprint = shown_sprint(issue))
        out << caller.send(:render, :partial => 'issues/expert_agile_sprint',
                                    :locals => { :sprint => sprint })
      end
      # Wherever the project plans with epics, board or planner alike, as the
      # issue form's epic picker.
      if RedmineExpertAgile::Epics.epic?(issue) && RedmineExpertAgile::Epics.planned_in?(issue.project)
        out << caller.send(:render, :partial => 'issues/expert_agile_epic_progress',
                                    :locals => { :epic => issue,
                                                 :progress => RedmineExpertAgile::Epics.progress([issue])[issue.id],
                                                 :new_tracker => RedmineExpertAgile::Epics.new_issue_tracker(issue) })
      end
      out
    end

    # The epic tree on an issue list sorted by parent task: the rows' epics
    # as a JSON island, read by expert_agile_issue_tree.js. A list in any
    # other order, or without epics, gets nothing.
    def view_issues_index_bottom(context = {})
      query = context[:query]
      return '' unless RedmineExpertAgile::IssueTree.applies?(query)

      data = RedmineExpertAgile::IssueTree.data(context[:issues])
      return '' if data.nil?

      context[:hook_caller].send(:render, :partial => 'issues/expert_agile_issue_tree',
                                          :locals => { :data => data })
    end

    # "Epics and stories" in the issue sidebar of a project that plans with
    # epics, above the saved queries.
    def view_issues_sidebar_planning_bottom(context = {})
      project = context[:project]
      return '' unless RedmineExpertAgile::IssueTree.views_offered?(project)

      context[:hook_caller].send(:render, :partial => 'issues/expert_agile_epic_views',
                                          :locals => { :project => project })
    end

    # Story points and the sprint in the bulk edit form.
    #
    # Core redraws the form when another target project is picked; the values
    # chosen so far come back in @issue_params and stay selected, as core's
    # own fields do.
    def view_issues_bulk_edit_details_bottom(context = {})
      issues = Array(context[:issues])
      view = context[:hook_caller]
      chosen = bulk_edit_agile_params(view)
      out = ''.html_safe
      if RedmineExpertAgile.use_story_points? && issues.any? { |issue| issue.story_points_available? }
        out << view.send(:render, :partial => 'issues/expert_agile_story_points_bulk_edit',
                                  :locals => { :selected => chosen['story_points'] })
      end
      sprints = bulk_edit_sprints(issues, view)
      if sprints
        out << view.send(:render, :partial => 'issues/expert_agile_sprint_bulk_edit',
                                  :locals => { :sprints => sprints, :selected => chosen['sprint_id'] })
      end
      out
    end

    private

    # The agile part of the bulk edit form's last submission, as a plain hash
    # with string keys; empty on the first render.
    def bulk_edit_agile_params(view)
      params = view.instance_variable_get(:@issue_params)
      agile = params.respond_to?(:key?) ? params[:expert_agile_data_attributes] : nil
      agile = agile.to_unsafe_h if agile.respond_to?(:to_unsafe_h)
      agile.is_a?(Hash) ? agile.stringify_keys : {}
    end

    # The sprints the bulk edit form offers: those every target project may
    # plan into — the project picked in the form, else the selected issues'
    # own — the way core narrows the target versions. Nil where the field has
    # no place, by the same rules as the issue form's selector: sprints off,
    # a project without the board module, or no right to plan in one of them
    # (the issue would drop the value). Also nil when the agile fields are not
    # editable on every issue. With no sprint in common the field is still
    # offered while one of the issues is in a sprint, as "none" takes it out.
    def bulk_edit_sprints(issues, view)
      return nil unless RedmineExpertAgile.sprints_on?

      safe = view.instance_variable_get(:@safe_attributes)
      return nil if safe && !safe.include?('expert_agile_data_attributes')

      target = view.instance_variable_get(:@target_project)
      projects = target ? [target] : issues.map(&:project).compact.uniq
      return nil if projects.empty?
      return nil unless projects.all? { |project| project.module_enabled?(:expert_agile) }
      # Issue#expert_agile_sprint_editable_by? asks the same for each issue.
      return nil unless projects.all? { |project| User.current.allowed_to?(:manage_expert_agile_backlog, project) }

      sprints = projects.map { |project| project.shared_expert_agile_sprints.available.sorted.to_a }.reduce(:&)
      return sprints if sprints.any?
      return sprints if ExpertAgileData.where(:issue_id => issues.map(&:id)).where.not(:sprint_id => nil).exists?

      nil
    end

    # A sprint shared with the issue's project is offered on that issue's form,
    # so its name is no secret to the reader; any other is named only when its
    # own project lets the reader see the board.
    def nameable_sprint(id, issue)
      sprint = ExpertAgileSprint.find_by(:id => id)
      return nil if sprint.nil?
      return sprint if issue.is_a?(Issue) && sprint.shared_with?(issue.project)
      return sprint if ExpertAgileSprint.visible.where(:id => sprint.id).exists?

      nil
    end

    # The sprint an issue is planned into, for its page: while sprints are on,
    # as for the form's selector, and where the issue's project plans with the
    # board or the planner, as for the issue list's sprint column. A sprint
    # the reader may not have named to them is shown under the list's neutral
    # label rather than left out, as an issue in some sprint is not the same
    # as one in none.
    def shown_sprint(issue)
      return nil unless issue.is_a?(Issue) && issue.project && RedmineExpertAgile.sprints_on?
      return nil unless RedmineExpertAgile::Patches::IssueQueryPatch.sprints_offered?(issue.project)

      data = issue.expert_agile_data
      return nil if data.nil? || data.sprint_id.nil?

      nameable_sprint(data.sprint_id, issue) ||
        RedmineExpertAgile::SprintQueryColumn::HiddenSprint.new(data.sprint_id)
    end

    def story_points_visible?(issue)
      agile_issue?(issue) && issue.story_points_available?
    end

    # The sprint selector is only useful once sprints are switched on and the
    # project actually has one to plan into.
    def sprint_visible?(issue)
      return false unless agile_issue?(issue)
      return false unless RedmineExpertAgile.sprints_on?
      # Offered only to someone who may plan: the form would drop it otherwise.
      return false unless issue.expert_agile_sprint_editable_by?(User.current)

      issue.project.shared_expert_agile_sprints.available.exists?
    end

    def agile_issue?(issue)
      issue.present? && issue.project.present? &&
        issue.project.module_enabled?(:expert_agile)
    end
  end
end
