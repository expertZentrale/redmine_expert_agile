require File.expand_path('../../test_helper', __FILE__)

# Story points and the sprint in Redmine's own bulk edit form (#100).
#
# The form offers the sprints every target project may plan into, the update
# goes through the same nested attributes as the issue form, and each agile
# field left at "no change" keeps the issues' values.
class ExpertAgileIssuesBulkEditTest < Redmine::ControllerTest
  tests IssuesController
  include Redmine::I18n

  fixtures :projects, :users, :email_addresses, :members, :member_roles, :roles,
           :enabled_modules, :trackers, :projects_trackers, :issue_statuses,
           :enumerations, :issues, :issue_categories, :versions,
           :workflows, :journals, :journal_details

  SPRINT_FIELD = 'select[name=?]'.freeze
  SPRINT_NAME = 'issue[expert_agile_data_attributes][sprint_id]'.freeze
  POINTS_NAME = 'issue[expert_agile_data_attributes][story_points]'.freeze

  def setup
    @project = Project.find(1)
    @project.enable_module!(:expert_agile)
    @project.enable_module!(:expert_agile_backlog)
    Role.find(1).add_permission!(:view_expert_agile_board, :manage_expert_agile_backlog)
    @sprint = sprint(@project, 'Sprint A', Date.new(2026, 1, 1))
    @other = sprint(@project, 'Sprint B', Date.new(2026, 1, 15))
    @issues = [Issue.find(1), Issue.find(2)]
    @request.session[:user_id] = 2
  end

  def teardown
    ExpertAgileData.delete_all
    ExpertAgileSprint.delete_all
  end

  # --- The form -------------------------------------------------------

  def test_the_form_offers_the_projects_sprints
    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => @issues.map(&:id) }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME do
      assert_select 'option[value=""]', :text => l(:label_no_change_option)
      assert_select 'option[value="none"]', :text => l(:label_none)
      assert_select 'option[value=?]', @sprint.id.to_s, :text => 'Sprint A'
      assert_select 'option[value=?]', @other.id.to_s, :text => 'Sprint B'
      assert_select 'option[selected]', 0
    end
  end

  def test_a_closed_sprint_is_not_offered
    @other.update_column(:status, ExpertAgileSprint::STATUS_CLOSED)

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => @issues.map(&:id) }
    end

    assert_select SPRINT_FIELD, SPRINT_NAME do
      assert_select 'option[value=?]', @sprint.id.to_s
      assert_select 'option[value=?]', @other.id.to_s, 0
    end
  end

  def test_no_sprint_field_while_sprints_are_off
    with_agile_settings('sprints_on' => '0') do
      get :bulk_edit, :params => { :ids => @issues.map(&:id) }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME, 0
  end

  # The issue would drop the value: planning is the planner's permission.
  def test_no_sprint_field_without_the_right_to_plan
    Role.find(1).remove_permission!(:manage_expert_agile_backlog)

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => @issues.map(&:id) }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME, 0
  end

  def test_no_sprint_field_without_the_board_module
    @project.disable_module!(:expert_agile)

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => @issues.map(&:id) }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME, 0
  end

  def test_no_sprint_field_without_a_sprint_to_plan_into_or_take_out_of
    ExpertAgileSprint.delete_all

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => @issues.map(&:id) }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME, 0
  end

  # Issues of two projects: only a sprint both may plan into is offered, the
  # way core offers only shared target versions.
  def test_issues_of_two_projects_get_the_sprints_they_share
    plan_in_online_store_too
    shared = sprint(@project, 'Company sprint', Date.new(2026, 2, 1),
                    :sharing => ExpertAgileSprint::SHARING_SYSTEM)

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => [1, 4] }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME do
      assert_select 'option[value=?]', shared.id.to_s
      assert_select 'option[value=?]', @sprint.id.to_s, 0
      assert_select 'option[value=?]', @other.id.to_s, 0
    end
  end

  # No sprint in common, but one of the issues is in a sprint: "none" can
  # still take it out, so the field stays with nothing else to choose.
  def test_with_no_sprint_in_common_the_field_still_offers_none
    plan_in_online_store_too
    plan(Issue.find(1), @sprint)

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => [1, 4] }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME do
      assert_select 'option', 2
      assert_select 'option[value="none"]'
    end
  end

  def test_no_sprint_field_where_one_project_may_not_plan
    plan_in_online_store_too
    Role.find(2).remove_permission!(:manage_expert_agile_backlog)
    sprint(@project, 'Company sprint', Date.new(2026, 2, 1), :sharing => ExpertAgileSprint::SHARING_SYSTEM)

    with_agile_settings('sprints_on' => '1') do
      get :bulk_edit, :params => { :ids => [1, 4] }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME, 0
  end

  # Core redraws the form when another target project is picked; the agile
  # values chosen so far stay selected, as core's own fields do.
  def test_a_redrawn_form_keeps_the_chosen_values
    with_agile_settings('sprints_on' => '1', 'story_points_on' => '1', 'sp_values' => '1,2,3,5,8') do
      post :bulk_edit, :params => {
        :ids => @issues.map(&:id),
        :issue => { :expert_agile_data_attributes => { :sprint_id => @other.id.to_s, :story_points => '5' } }
      }
    end

    assert_response :success
    assert_select SPRINT_FIELD, SPRINT_NAME do
      assert_select 'option[selected][value=?]', @other.id.to_s
    end
    assert_select SPRINT_FIELD, POINTS_NAME do
      assert_select 'option[selected][value="5"]'
    end
  end

  # --- The update -----------------------------------------------------

  def test_bulk_update_plans_the_issues_into_a_sprint_and_journals_it
    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :expert_agile_data_attributes => { :sprint_id => @sprint.id.to_s } }
    }

    assert_response :redirect
    @issues.each do |issue|
      assert_equal @sprint.id, sprint_id_of(issue)
      detail = JournalDetail.joins(:journal)
                            .where(:journals => { :journalized_type => 'Issue', :journalized_id => issue.id })
                            .find_by(:prop_key => 'expert_agile_sprint_id')
      assert detail, "issue #{issue.id} has no journal of its sprint change"
      assert_equal @sprint.id.to_s, detail.value
    end
  end

  def test_bulk_update_moves_the_issues_to_another_sprint
    @issues.each { |issue| plan(issue, @sprint) }

    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :expert_agile_data_attributes => { :sprint_id => @other.id.to_s } }
    }

    assert_response :redirect
    @issues.each { |issue| assert_equal @other.id, sprint_id_of(issue) }
  end

  def test_none_takes_the_issues_out_of_their_sprint
    @issues.each { |issue| plan(issue, @sprint) }

    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :expert_agile_data_attributes => { :sprint_id => 'none' } }
    }

    assert_response :redirect
    @issues.each { |issue| assert_nil sprint_id_of(issue) }
  end

  # Each agile field on its own: setting story points must not take the
  # issues out of their sprint, and the other way round.
  def test_story_points_alone_keep_the_sprint
    @issues.each { |issue| plan(issue, @sprint) }

    with_agile_settings('story_points_on' => '1') do
      patch :bulk_update, :params => {
        :ids => @issues.map(&:id),
        :issue => { :expert_agile_data_attributes => { :story_points => '5', :sprint_id => '' } }
      }
    end

    assert_response :redirect
    @issues.each do |issue|
      assert_equal @sprint.id, sprint_id_of(issue)
      assert_equal 5, ExpertAgileData.where(:issue_id => issue.id).pick(:story_points)
    end
  end

  def test_a_sprint_alone_keeps_the_story_points
    @issues.each do |issue|
      issue.expert_agile_data!.update!(:story_points => 3)
    end

    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :expert_agile_data_attributes => { :story_points => '', :sprint_id => @sprint.id.to_s } }
    }

    assert_response :redirect
    @issues.each do |issue|
      assert_equal @sprint.id, sprint_id_of(issue)
      assert_equal 3, ExpertAgileData.where(:issue_id => issue.id).pick(:story_points)
    end
  end

  def test_no_change_writes_no_agile_row
    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :priority_id => 6,
                  :expert_agile_data_attributes => { :story_points => '', :sprint_id => '' } }
    }

    assert_response :redirect
    assert_equal 6, Issue.find(1).priority_id
    assert_equal 0, ExpertAgileData.where(:issue_id => @issues.map(&:id)).count
  end

  # The value is whatever the request says; the issue still refuses a sprint
  # its project may not plan into.
  def test_bulk_update_refuses_a_sprint_of_an_unrelated_project
    foreign = sprint(Project.find(2), 'Confidential sprint', Date.new(2026, 1, 1))

    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :expert_agile_data_attributes => { :sprint_id => foreign.id.to_s } }
    }

    @issues.each { |issue| assert_nil sprint_id_of(issue) }
  end

  def test_bulk_update_ignores_the_sprint_without_the_right_to_plan
    Role.find(1).remove_permission!(:manage_expert_agile_backlog)

    patch :bulk_update, :params => {
      :ids => @issues.map(&:id),
      :issue => { :expert_agile_data_attributes => { :sprint_id => @sprint.id.to_s } }
    }

    @issues.each { |issue| assert_nil sprint_id_of(issue) }
  end

  private

  def sprint(project, name, start, attributes = {})
    ExpertAgileSprint.create!({ :project => project, :name => name,
                                :start_date => start, :end_date => start + 13 }.merge(attributes))
  end

  # User 2 is a developer in project 2 (fixtures), whose issue 4 then joins
  # issues of project 1 in one bulk edit.
  def plan_in_online_store_too
    online_store = Project.find(2)
    online_store.enable_module!(:expert_agile)
    online_store.enable_module!(:expert_agile_backlog)
    Role.find(2).add_permission!(:edit_issues, :manage_expert_agile_backlog)
  end

  def plan(issue, sprint)
    issue.expert_agile_data!.update!(:sprint_id => sprint.id)
  end

  def sprint_id_of(issue)
    ExpertAgileData.where(:issue_id => issue.id).pick(:sprint_id)
  end
end
