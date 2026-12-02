require File.expand_path('../../test_helper', __FILE__)

class ExpertAgileSprintNavigationTest < Redmine::IntegrationTest
  fixtures :projects, :users, :email_addresses, :members, :member_roles, :roles,
           :enabled_modules, :trackers, :projects_trackers, :issue_statuses,
           :enumerations, :issues, :issue_categories, :versions, :workflows, :queries

  def test_sprint_links_from_planner_and_charts_keep_the_board_session_options
    project = Project.find(1)
    project.enable_module!(:expert_agile)
    project.enable_module!(:expert_agile_backlog)
    Role.find(1).add_permission!(:view_expert_agile_board, :view_expert_agile_backlog, :view_expert_agile_charts)
    sprint = ExpertAgileSprint.create!(:project => project, :name => 'Sprint one',
                                       :start_date => Date.current, :end_date => Date.current + 14)
    status = Issue.find(1).status
    log_user('jsmith', 'jsmith')

    board_path = project_expert_agile_board_path(project)
    [project_expert_agile_backlog_path(project), project_expert_agile_charts_path(project)].each do |source_path|
      get board_path, :params => { :set_filter => '1', :board_status_ids => [status.id], :c => ['priority'] }
      assert_response :success

      get source_path
      assert_response :success
      link = css_select('a.ea-sprint-link').first['href']
      assert_equal({ 'sprint_id' => sprint.id.to_s }, Rack::Utils.parse_nested_query(URI.parse(link).query))

      get link
      assert_response :success
      assert_select 'h2', :text => /Sprint one/
      assert_select 'th.ea-column-header', 1
      assert_select '#ea_status_' + status.id.to_s + '[checked]', 1
      assert_includes Rack::Utils.parse_nested_query(URI.parse(css_select('a.ea-sprint-link').first['href']).query)['c'], 'priority'

      get board_path
      assert_response :success
      assert_select 'h2', :text => /Sprint one/
      assert_select 'th.ea-column-header', 1
    end
  end
end
