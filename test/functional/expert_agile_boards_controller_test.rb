require File.expand_path('../../test_helper', __FILE__)

class ExpertAgileBoardsControllerTest < Redmine::ControllerTest
  tests ExpertAgileBoardsController
  include Redmine::I18n

  fixtures :projects, :users, :email_addresses, :members, :member_roles, :roles,
           :enabled_modules, :trackers, :projects_trackers, :issue_statuses,
           :enumerations, :issues, :issue_categories, :versions,
           :workflows, :queries

  def setup
    @project = Project.find(1)
    @project.enable_module!(:expert_agile)
    @role = Role.find(1)
    @role.add_permission!(:view_expert_agile_board, :edit_expert_agile_board)
    @issue = Issue.find(1)
    @request.session[:user_id] = 2
  end

  def teardown
    ExpertAgileData.delete_all
    ExpertAgileColor.delete_all
  end

  # --- Rendering -------------------------------------------------------

  def test_index_renders_the_board
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'div#ea-board'
    assert_select 'th.ea-column-header'
    assert_select 'div.ea-card'
  end

  def test_index_without_a_project_renders_the_global_board
    get :index

    assert_response :success
    assert_select 'div#ea-board'
    assert_select 'th.ea-column-header'
  end

  def test_the_global_board_carries_issues_of_more_than_one_project
    other = Project.find(5)
    other.enable_module!(:expert_agile)
    unless Member.exists?(:project_id => other.id, :user_id => 2)
      Member.create!(:project => other, :principal => User.find(2), :roles => [@role])
    end

    get :index

    assert_response :success
    ids = css_select('div.ea-card').map { |c| c['id'][/\d+/].to_i }
    assert ids.any?, 'the global board rendered no cards at all'
    projects = Issue.where(:id => ids).distinct.pluck(:project_id)
    assert projects.size > 1,
           "expected cards from several projects, got #{projects.inspect}"
  end

  def test_the_application_menu_entry_is_marked_selected_on_the_global_board
    get :index

    assert_response :success
    # Redmine marks an entry selected only when current_menu_item equals its
    # name, so this fails the moment the two drift apart again.
    assert_select '#main-menu a.expert-agile.selected'
  end

  def test_index_emits_a_json_island_and_no_inline_script_of_our_own
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'script#ea-board-data[type=?]', 'application/json'
    # Our markup must contain no executable inline script, so the board works
    # under `script-src 'self'`. Redmine's own layout emits inline scripts
    # (importmap, warnLeavingUnsaved), which is outside the plugin's control —
    # so this asserts about the board subtree, not the whole page.
    assert_select 'div#ea-board script', false,
                  'the board must not contain inline <script>'
    assert_select 'div.ea-card script', false,
                  'cards must be markup only — they are re-injected after a move'
    assert_select 'div#ea-board [onclick]', false, 'no inline event handlers'
  end

  # --- Context menu ----------------------------------------------------
  #
  # The menu is Redmine's own context_menu.js. It needs a form around the
  # cards that names the menu's address, one .hascontextmenu element per
  # issue and a checkbox in it carrying the issue id — and nothing inline.

  def test_index_offers_redmine_s_issue_context_menu_on_the_cards
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'script[src*=?]', 'context_menu'
    assert_select 'form#ea-board-form[data-cm-url=?]',
                  Rails.application.routes.url_helpers.issues_context_menu_path do
      assert_select 'div#ea-board'
      assert_select "div#ea-card-#{@issue.id}.hascontextmenu" do
        assert_select 'input[type=checkbox][name=?][value=?]', 'ids[]', @issue.id.to_s
        # A way to the menu without a right click.
        assert_select 'a.js-contextmenu'
      end
    end
  end

  def test_the_context_menu_comes_back_to_the_board_it_was_opened_on
    get :index, :params => { :project_id => @project.id, :set_filter => '1' }

    assert_response :success
    back = css_select('form#ea-board-form input[name=back_url]').first
    assert back, 'the board form carries no back_url'
    assert_match %r{\A/projects/(#{@project.id}|#{@project.identifier})/expert_agile/board\?}, back['value']
    assert_includes back['value'], 'set_filter=1'
  end

  # --- Options panel ---------------------------------------------------
  #
  # These go through the controller with real request parameters on purpose.
  # The model-level tests pass plain hashes, which hid that
  # ActionController::Parameters does not implement each_with_object and the
  # whole board 500'd the moment anyone touched a WIP limit.

  def test_index_renders_the_options_panel
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'form#ea_query_form'
    assert_select 'fieldset#filters'
    assert_select '#ea-columns-options input[name=?]', 'board_status_ids[]'
    assert_select 'select#color_base'
    assert_select 'input[name=?]', 'show_avatar'
  end

  def test_board_columns_follow_the_selected_statuses
    chosen = IssueStatus.sorted.first(2)

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :board_status_ids => chosen.map { |s| s.id.to_s } }

    assert_response :success
    assert_select 'th.ea-column-header[data-column-id]', :count => chosen.size
    chosen.each do |status|
      assert_select "th.ea-column-header[data-column-id=?] .ea-column-name", status.id.to_s,
                    :text => status.name
    end
  end

  def test_wip_limits_are_applied_from_request_parameters
    status_id = @issue.status_id

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :board_status_ids => [status_id.to_s],
                             :wip_limits => { status_id.to_s => %w(1 2) } }

    assert_response :success
    assert_select "th.ea-column-header[data-column-id=?] .ea-column-wip", status_id.to_s,
                  :text => '1-2'
    # The fixture project has more than two issues in this status, so the limit
    # is breached — and the move must still not be blocked anywhere.
    assert_select 'th.ea-column-header.ea-wip-over'
  end

  def test_custom_column_order_is_applied_to_headers_and_cells_and_stays_in_session
    first, second, third, hidden = IssueStatus.sorted.first(4).map { |status| status.id.to_s }
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :board_status_ids => [first, second, third],
                             :board_column_order => "#{hidden},#{second},invalid,#{first},#{second},999999",
                             :wip_limits => { second => %w(1 3) } }

    assert_response :success
    assert_equal [second, first, third], css_select('th[data-column-id]').map { |header| header['data-column-id'] }
    assert_equal [second, first, third], css_select('td.ea-cell').map { |cell| cell['data-column-id'] }
    assert_select 'th[data-column-id=?] .ea-column-wip', second, :text => '1-3'

    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_equal [second, first, third], css_select('th[data-column-id]').map { |header| header['data-column-id'] }
  end

  def test_applied_options_survive_a_reload
    # The options panel is a GET form, so without session persistence every
    # setting would live only in the URL and vanish the moment the page was
    # reloaded or reached again from the project menu.
    status_id = @issue.status_id
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :board_status_ids => [status_id.to_s],
                             :wip_limits => { status_id.to_s => ['', '5'] },
                             :group_by => 'tracker', :color_base => 'priority',
                             :show_avatar => '0' }
    assert_response :success

    # Same page again, with no parameters at all.
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'th.ea-column-header[data-column-id]', :count => 1
    assert_select "th.ea-column-header[data-column-id=?] .ea-column-wip", status_id.to_s,
                  :text => '5'
    assert_select 'tr.ea-swimlane-title th', :minimum => 1
    assert_select 'img.ea-avatar', false
  end

  def test_session_board_is_scoped_to_its_project
    status_id = @issue.status_id
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :board_status_ids => [status_id.to_s] }
    assert_response :success

    # A different project must not inherit the first project's columns.
    other = Project.find(5)
    other.enable_module!(:expert_agile)
    get :index, :params => { :project_id => other.id }

    assert_response :success
    assert_select 'th.ea-column-header[data-column-id]', :minimum => 1
  end

  def test_another_users_private_board_is_not_reachable_by_id
    private_to_someone_else = ExpertAgileQuery.create!(:name => 'Not yours', :project => @project,
                                                       :user => User.find(3),
                                                       :visibility => Query::VISIBILITY_PRIVATE)

    assert_raise ActiveRecord::RecordNotFound do
      get :index, :params => { :project_id => @project.id,
                               :query_id => private_to_someone_else.id }
    end
  end

  def test_a_saved_backlog_or_chart_cannot_be_opened_as_a_board
    # Both are STI subclasses, so an unqualified ExpertAgileQuery lookup matches
    # them — and `visible` would then gate them on this class's view_permission,
    # the board's. Someone with board access but no backlog or charts permission
    # could otherwise read their name and filters by id.
    @project.enable_module!(:expert_agile_backlog)
    backlog = ExpertAgileBacklogQuery.create!(:name => 'A backlog', :project => @project,
                                              :user => User.find(2),
                                              :visibility => Query::VISIBILITY_PUBLIC)
    chart = ExpertAgileChartsQuery.create!(:name => 'A chart', :project => @project,
                                           :user => User.find(2),
                                           :visibility => Query::VISIBILITY_PUBLIC)

    [backlog, chart].each do |query|
      assert_raise ActiveRecord::RecordNotFound, "#{query.class} must not open as a board" do
        get :index, :params => { :project_id => @project.id, :query_id => query.id }
      end
    end
  end

  def test_a_board_that_turns_private_is_dropped_from_the_session
    # The session holds only an id, and it outlives the query it points at.
    # Restoring by id alone means the owner making a shared board private has no
    # effect until the viewer's session happens to end.
    shared = ExpertAgileQuery.create!(:name => 'Was shared', :project => @project,
                                      :user => User.find(3),
                                      :visibility => Query::VISIBILITY_PUBLIC)

    get :index, :params => { :project_id => @project.id, :query_id => shared.id }
    assert_response :success
    assert_select 'h2', :text => 'Was shared'

    shared.update!(:visibility => Query::VISIBILITY_PRIVATE)

    # Same session, no params — the restore path.
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'h2', { :text => 'Was shared', :count => 0 },
                  'a board the user may no longer open must not come back from the session'
  end

  def test_swimlanes_are_applied
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :group_by => 'tracker' }

    assert_response :success
    assert_select 'tr.ea-swimlane-title th', :minimum => 1
  end

  def test_only_record_fields_are_offered_as_swimlanes
    User.find(2).update!(:admin => true) # so is_private would be offered too
    fields = ExpertAgileQuery.new(:project => @project).groupable_columns.map { |column| column.name.to_s }

    assert_includes fields, 'assigned_to'
    assert_includes fields, 'fixed_version'
    %w[done_ratio start_date due_date created_on updated_on closed_on is_private].each do |field|
      assert_not_includes fields, field
    end
  end

  def test_every_offered_swimlane_field_renders_a_board
    User.find(2).update!(:admin => true)
    ExpertAgileQuery.new(:project => @project).groupable_columns.each do |column|
      get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => column.name.to_s }

      assert_response :success, "grouping by #{column.name}"
      assert_select 'tr.ea-swimlane-title', { :minimum => 1 }, "lanes for #{column.name}"
    end
  end

  def test_a_board_grouped_by_a_plain_field_renders_ungrouped
    # A board saved before these fields were withdrawn must still open.
    board = ExpertAgileQuery.new(:name => 'By due date', :project => @project, :user => User.find(2),
                                 :visibility => Query::VISIBILITY_PUBLIC)
    board.group_by = 'due_date'
    board.save!(:validate => false)

    get :index, :params => { :project_id => @project.id, :query_id => board.id }

    assert_response :success
    assert_select 'tr.ea-swimlane-title', 0
    assert_select 'div.ea-card', :minimum => 1
  end

  def test_a_field_no_issue_has_still_groups_into_one_none_lane
    Issue.update_all(:category_id => nil)

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'category' }

    assert_response :success
    assert_select 'tr.ea-swimlane-title .ea-swimlane-name', :count => 1,
                  :text => l(:label_expert_agile_swimlane_none_value)
  end

  def test_swimlane_band_spans_every_column
    # A lane has to read as one band across the board. A narrow label cell on
    # the left leaves the row visually unconnected across the columns.
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :group_by => 'tracker' }

    assert_response :success
    columns = css_select('thead th.ea-column-header[data-column-id]').size
    assert_operator columns, :>, 0
    assert_select 'tr.ea-swimlane-title th' do |cells|
      cells.each do |cell|
        assert_equal columns.to_s, cell['colspan'],
                     'the lane band must span every column'
      end
    end
  end

  def test_swimlane_band_carries_its_own_totals
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :group_by => 'tracker' }

    assert_response :success
    assert_select 'tr.ea-swimlane-title .ea-swimlane-count', :minimum => 1
  end

  def test_swimlanes_are_given_distinguishable_colours
    # Grouping by a field with several values must not paint every lane the
    # same hue, or the bands stop carrying information.
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :group_by => 'priority' }

    assert_response :success
    accents = css_select('tr.ea-swimlane-title.ea-lane-colored').map do |row|
      row['style'].to_s[/--ea-accent:\s*(#\h{6})/, 1]
    end.compact
    assert accents.any?, 'lanes must carry an accent colour'
    if accents.size > 1
      assert_operator accents.uniq.size, :>, 1,
                      'adjacent lanes must not all share one colour'
    end
  end

  def test_colour_basis_is_applied
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :color_base => 'priority' }

    assert_response :success
    assert_select 'div.ea-card.ea-colored[style*=?]', '--ea-accent: #'
    assert_select 'div.ea-card.ea-colored[style*=?]', '--ea-tint: #'
  end

  def test_a_freely_picked_colour_reaches_the_card
    ExpertAgileColor.create!(:container => @issue.tracker, :color => '#123abc')

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :color_base => 'tracker' }

    assert_response :success
    assert_select "div.ea-card[data-issue-id='#{@issue.id}'][style*=?]", '--ea-accent: #123abc'
  end

  def test_an_uncoloured_board_carries_no_colour_markup
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :color_base => 'none' }

    assert_response :success
    assert_select 'div.ea-card.ea-colored', false
    assert_select 'div.ea-card[style]', false
  end

  def test_card_fields_come_from_the_query_columns
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :c => %w(status priority) }

    assert_response :success
    assert_select 'dl.ea-card-fields dt', :minimum => 1
  end

  def test_cards_carry_their_epic_as_a_badge
    epic = Issue.generate!(:project => @project, :tracker_id => 2, :subject => 'Checkout epic')
    story = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => epic.id)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      get :index, :params => { :project_id => @project.id, :set_filter => '1',
                               :c => %w(tracker epic) }
    end

    assert_response :success
    assert_select "#ea-card-#{story.id} .ea-card-epic a[href=?]", "/issues/#{epic.id}",
                  :text => 'Checkout epic'
    assert_select "#ea-card-#{epic.id}", false, 'the epic itself is hidden by default'
    assert_select 'dl.ea-card-fields dt', :text => l(:label_expert_agile_epic), :count => 0
    assert_select 'input#hide_epics[type=checkbox][checked]'
  end

  def test_a_subtask_card_names_its_story_after_its_epic
    epic = Issue.generate!(:project => @project, :tracker_id => 2, :subject => 'Checkout epic')
    story = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => epic.id,
                            :subject => 'Pay by card')
    subtask = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => story.id)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      get :index, :params => { :project_id => @project.id, :set_filter => '1', :c => %w(tracker epic) }
    end

    assert_response :success
    assert_select "#ea-card-#{subtask.id} .ea-card-epic a[href=?]", "/issues/#{epic.id}"
    assert_select "#ea-card-#{subtask.id} .ea-card-story a[href=?]", "/issues/#{story.id}"
    assert_select "#ea-card-#{story.id} .ea-card-story", false, 'a story hangs straight under its epic'
  end

  def test_a_story_card_folds_out_its_subtasks
    story = Issue.generate!(:project => @project, :tracker_id => 1, :subject => 'Story')
    done = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => story.id, :subject => 'Done one')
    Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => story.id, :subject => 'Open one')
    done.update_column(:status_id, IssueStatus.where(:is_closed => true).first.id)

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :f => ['status_id'], :op => { 'status_id' => '*' }, :c => %w(tracker subtasks) }

    assert_response :success
    assert_select "#ea-card-#{story.id} details.ea-card-subtasks summary",
                  :text => l(:label_expert_agile_subtasks_done, :closed => 1, :total => 2)
    assert_select "#ea-card-#{story.id} details.ea-card-subtasks li.ea-subtask", 2
    assert_select "#ea-card-#{story.id} li.ea-subtask-closed a[href=?]", "/issues/#{done.id}"
    assert_select 'dl.ea-card-fields dt', :text => l(:label_expert_agile_subtasks), :count => 0
  end

  def test_moving_a_subtask_redraws_its_storys_card
    story = Issue.generate!(:project => @project, :tracker_id => 1, :subject => 'Story')
    subtask = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => story.id)
    closed = IssueStatus.where(:is_closed => true).detect { |status| subtask.new_statuses_allowed_to(User.find(2)).include?(status) }
    skip 'workflow offers no closed status' if closed.nil?

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :c => %w(tracker subtasks) }
    put :update, :params => { :id => subtask.id, :status_id => closed.id }, :format => :js

    assert_response :success
    related = JSON.parse(response.body)['relatedCards']
    assert_equal [story.id], related.map { |card| card['issueId'] }
    assert_includes related.first['card'], l(:label_expert_agile_subtasks_done, :closed => 1, :total => 1)
  end

  def test_moving_a_story_between_epic_lanes_redraws_both_epics
    epic_a = Issue.generate!(:project => @project, :tracker_id => 2, :subject => 'Epic A')
    epic_b = Issue.generate!(:project => @project, :tracker_id => 2, :subject => 'Epic B')
    story = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => epic_a.id)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'epic',
                               :hide_epics => '0', :c => %w(tracker subtasks) }
      put :update, :params => { :id => story.id, :status_id => story.status_id,
                                :swimlane_field => 'epic', :swimlane_id => epic_b.id.to_s }, :format => :js
    end

    assert_response :success
    assert_equal [epic_a.id, epic_b.id].sort,
                 JSON.parse(response.body)['relatedCards'].map { |card| card['issueId'] }.sort
  end

  def test_the_epic_options_stay_away_while_epics_are_off
    with_agile_settings('epic_tracker_ids' => '') do
      get :index, :params => { :project_id => @project.id }
    end

    assert_response :success
    assert_select 'input#hide_epics', false
    assert_select '.ea-card-epic', false
  end

  def test_created_and_updated_are_available_as_card_fields
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :c => %w(created_on updated_on) }

    assert_response :success
    assert_select 'dl.ea-card-fields dt', :text => l(:field_created_on), :minimum => 1
    assert_select 'dl.ea-card-fields dt', :text => l(:field_updated_on), :minimum => 1
  end

  def test_time_in_status_card_field
    # Redmine has no such attribute, so this is the board's own column, answered
    # from one grouped journal query rather than a lookup per card.
    issue = Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id)
    journal = Journal.create!(:journalized => issue, :user => User.find(2))
    journal.update_columns(:created_on => 5.days.ago)
    JournalDetail.create!(:journal_id => journal.id, :property => 'attr',
                          :prop_key => 'status_id', :old_value => '1',
                          :value => issue.status_id.to_s)

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :c => %w(day_in_state) }

    assert_response :success
    assert_select 'dl.ea-card-fields dt', :text => l(:label_expert_agile_day_in_state), :minimum => 1
    assert_select "div#ea-card-#{issue.id} dl.ea-card-fields dd", :text => l(:label_expert_agile_days_count, :count => 5)
  end

  def test_time_in_status_falls_back_to_creation_for_untouched_issues
    fresh = Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id)

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :c => %w(day_in_state) }

    assert_response :success
    assert_select "div#ea-card-#{fresh.id} dl.ea-card-fields dd",
                  :text => l(:label_expert_agile_today)
  end

  def test_description_excerpt_is_shown_when_selected
    issue = Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id,
                            :description => 'h1. Heading' + "\n\n" + ('lorem ipsum ' * 60))

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :c => %w(description) }

    assert_response :success
    excerpt = css_select("div#ea-card-#{issue.id} p.ea-card-description").first
    assert_not_nil excerpt, 'the description excerpt must be rendered'
    assert excerpt.text.length <= RedmineExpertAgile.card_description_length + 10,
           'the excerpt must be short'
    # A card is a summary: wiki markup would drag headings and tables into it.
    assert_select "div#ea-card-#{issue.id} p.ea-card-description h1", false
  end

  def test_description_excerpt_strips_html_and_survives_long_tokens
    # Descriptions ingested from email are full of HTML and start with a long
    # unbroken token (an address), which is what makes a whitespace-separated
    # truncation collapse to a few characters.
    long_address = 'sender.with.a.very.long.name@some.extremely.long.example.domain.invalid'
    issue = Issue.generate!(
      :project_id => @project.id, :status_id => @issue.status_id,
      :description => "test2 <img src='x'/> <b>bold</b> Von: #{long_address} " + ('wort ' * 60)
    )

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :c => %w(description) }

    assert_response :success
    excerpt = css_select("div#ea-card-#{issue.id} p.ea-card-description").first.text
    assert_not_includes excerpt, '<img', 'HTML must be stripped, not escaped into view'
    assert_not_includes excerpt, '<b>'
    assert_operator excerpt.length, :>, 60,
                    'a long token must not collapse the excerpt to a few characters'
  end

  def test_description_is_not_shown_unless_selected
    Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id,
                    :description => 'some text')

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :c => %w(tracker) }

    assert_response :success
    assert_select 'p.ea-card-description', false
  end

  def test_description_is_offered_in_the_options_panel
    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select 'fieldset#options input[type=checkbox][name=?][value=?]', 'c[]', 'description'
  end

  def test_avatar_can_be_switched_off
    get :index, :params => { :project_id => @project.id, :set_filter => '1', :show_avatar => '0' }

    assert_response :success
    assert_select 'img.ea-avatar', false
  end

  # --- Sidebar ---------------------------------------------------------

  def test_sidebar_lists_saved_boards_and_the_other_agile_views
    mine = ExpertAgileQuery.create!(:name => 'Mine', :project => @project,
                                    :user => User.find(2),
                                    :visibility => Query::VISIBILITY_PRIVATE)
    shared = ExpertAgileQuery.create!(:name => 'Shared', :project => @project,
                                      :user => User.find(1),
                                      :visibility => Query::VISIBILITY_PUBLIC)

    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select '#sidebar a', :text => mine.name
    assert_select '#sidebar a', :text => shared.name
    assert_select '#sidebar ul.ea-sidebar-nav a', :minimum => 1
  end

  def test_sidebar_does_not_list_chart_queries_among_the_boards
    # ExpertAgileChartsQuery is a subclass, so an unqualified lookup would show
    # saved charts in the boards list.
    ExpertAgileChartsQuery.create!(:name => 'A chart', :project => @project,
                                   :user => User.find(2),
                                   :visibility => Query::VISIBILITY_PUBLIC)

    get :index, :params => { :project_id => @project.id }

    assert_response :success
    assert_select '#sidebar a', { :text => 'A chart', :count => 0 }
  end

  def test_index_is_narrowed_to_the_sprint_in_the_url
    sprint = ExpertAgileSprint.create!(:project => @project, :name => 'Sprint A',
                                       :start_date => Date.new(2026, 1, 1),
                                       :end_date => Date.new(2026, 1, 14))
    data = @issue.expert_agile_data || @issue.build_expert_agile_data
    data.sprint_id = sprint.id
    data.save!

    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :sprint_id => sprint.id }

    assert_response :success
    assert_select 'div.ea-card', 1
    assert_select "div.ea-card[data-issue-id='#{@issue.id}']"
    assert_select 'select#sprint_id option[selected][value=?]', sprint.id.to_s
  end

  def test_index_survives_a_sprint_id_sent_as_an_array
    get :index, :params => { :project_id => @project.id, :set_filter => '1',
                             :sprint_id => ['41'] }

    assert_response :success
    assert_select 'div.ea-card', 0
  end

  def test_index_shows_only_active_sprint_cards
    active = ExpertAgileSprint.create!(:project => @project, :name => 'Current sprint',
                                      :start_date => Date.current, :end_date => Date.current + 14,
                                      :status => ExpertAgileSprint::STATUS_ACTIVE)
    next_sprint = ExpertAgileSprint.create!(:project => @project, :name => 'Next sprint',
                                           :start_date => Date.current + 15, :end_date => Date.current + 29)
    other, backlog = 2.times.map do |index|
      copy = @issue.dup
      copy.subject = "Sprint board control #{index}"
      copy.save!
      copy
    end
    @issue.create_expert_agile_data!(:sprint_id => active.id)
    other.create_expert_agile_data!(:sprint_id => next_sprint.id)

    get :index, :params => { :project_id => @project.id, :set_filter => '1' }
    assert_response :success
    [@issue, other, backlog].each do |issue|
      assert_select "div.ea-card[data-issue-id='#{issue.id}']", 1
    end

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :sprint_id => 'active' }
    assert_response :success
    assert_select 'div.ea-card', 1
    assert_select "div.ea-card[data-issue-id='#{@issue.id}']", 1
    assert_select 'select#sprint_id option[selected][value=active]', 1
    link = css_select('a.ea-sprint-link[aria-current=page]').first['href']
    assert_equal 'active', Rack::Utils.parse_nested_query(URI.parse(link).query)['sprint_id']
  end

  def test_sprint_sidebar_carries_board_options_and_separates_editing
    sprint, other = %w[First Second].each_with_index.map do |name, index|
      start = Date.current + index * 15
      ExpertAgileSprint.create!(:project => @project, :name => name,
                                :start_date => start, :end_date => start + 14,
                                :status => index.zero? ? ExpertAgileSprint::STATUS_OPEN : ExpertAgileSprint::STATUS_ACTIVE)
    end
    @issue.create_expert_agile_data!(:sprint_id => other.id)
    board_params = { :project_id => @project.id, :set_filter => '1', :sprint_id => sprint.id,
                     :board_status_ids => [@issue.status_id.to_s], :c => ['assigned_to'],
                     :f => ['tracker_id'], :op => { 'tracker_id' => '=' },
                     :v => { 'tracker_id' => [@issue.tracker_id.to_s] }, :show_avatar => '0' }

    get :index, :params => board_params
    assert_response :success
    assert_select 'h2', :text => /First/
    assert_select 'th.ea-column-header', 1
    assert_select 'a.ea-sprint-link[aria-current=page]', :text => 'First', :count => 1
    assert_select 'a.ea-sprint-link:not(.selected) .ea-sprint-badge', :text => 'Active', :count => 1
    assert_select 'a.ea-sprint-edit', 0

    link = css_select('a.ea-sprint-link.ea-sprint-active').first['href']
    state = Rack::Utils.parse_nested_query(URI.parse(link).query)
    assert_equal other.id.to_s, state['sprint_id']
    assert_includes state['c'], 'assigned_to'
    assert_equal board_params[:v], state['v']
    assert_equal '0', state['show_avatar']
    get :index, :params => state.merge(:project_id => @project.id)
    assert_response :success
    assert_select 'h2', :text => /Second/
    assert_select 'th.ea-column-header', 1
    assert_select "div.ea-card[data-issue-id='#{@issue.id}']", 1

    @role.add_permission!(:manage_expert_agile_sprints)
    get :index, :params => board_params
    assert_response :success
    assert_select 'a.ea-sprint-edit[href=?]', edit_project_expert_agile_sprint_path(@project, sprint), 1
  end

  def test_sprint_sidebar_only_overrides_a_saved_board_for_the_request
    sprint = ExpertAgileSprint.create!(:project => @project, :name => 'Sprint one',
                                      :start_date => Date.current, :end_date => Date.current + 14)
    query = ExpertAgileQuery.create!(:project => @project, :name => 'My saved board', :user_id => 2,
                                     :column_names => [:tracker])
    get :index, :params => { :project_id => @project.id, :query_id => query.id, :set_filter => '1',
                             :c => ['priority'], :f => [''], :group_by => 'assigned_to',
                             :sort => 'priority:desc', :wip_limits => { @issue.status_id.to_s => ['', '3'] } }
    assert_response :success
    link = css_select('a.ea-sprint-link').first['href']
    state = Rack::Utils.parse_nested_query(URI.parse(link).query)
    assert_equal query.id.to_s, state['query_id']
    assert_equal sprint.id.to_s, state['sprint_id']
    assert_equal [''], state['f']
    assert_includes state['c'], 'priority'
    assert_equal 'assigned_to', state['group_by']
    assert_equal 'priority:desc', state['sort']
    assert_equal ['', '3'], state['wip_limits'][@issue.status_id.to_s]

    get :index, :params => state.merge(:project_id => @project.id)
    assert_response :success
    assert_select 'h2', :text => 'My saved board: Sprint one'
    payload = JSON.parse(css_select('#ea-board-data').first.text)
    assert_equal sprint.id.to_s, payload.dig('stateParams', 'sprint_id')
    assert_includes payload.dig('stateParams', 'c'), 'priority'
    assert_nil query.reload.sprint_id
    assert_equal [:tracker], query.column_names

    get :index, :params => { :project_id => @project.id, :query_id => query.id }
    assert_response :success
    assert_select 'h2', :text => 'My saved board'

    # A link from the planner or charts has no query_id or set_filter.
    get :index, :params => { :project_id => @project.id, :sprint_id => sprint.id }
    assert_response :success
    assert_select 'h2', :text => 'My saved board: Sprint one'
    payload = JSON.parse(css_select('#ea-board-data').first.text)
    assert_equal query.id, payload.dig('stateParams', 'query_id')
    assert_equal sprint.id.to_s, payload.dig('stateParams', 'sprint_id')

    get :index, :params => { :project_id => @project.id }
    assert_response :success
    assert_select 'h2', :text => 'My saved board'
  end

  def test_sprint_sidebar_lists_shared_sprints_without_edit_links
    @role.add_permission!(:manage_expert_agile_sprints)
    other_project = Project.find(2)
    shared = ExpertAgileSprint.create!(:project => other_project, :name => 'Shared sprint',
                                        :start_date => Date.current, :end_date => Date.current + 14,
                                        :sharing => ExpertAgileSprint::SHARING_SYSTEM)

    get :index, :params => { :project_id => @project.id }
    assert_response :success
    assert_select 'a.ea-sprint-link', :text => shared.name, :count => 1
    assert_select 'a.ea-sprint-edit', 0
  end

  def test_index_requires_the_view_permission
    @role.remove_permission!(:view_expert_agile_board)

    get :index, :params => { :project_id => @project.id }

    assert_response :forbidden
  end

  def test_index_requires_the_module
    @project.disable_module!(:expert_agile)

    get :index, :params => { :project_id => @project.id }

    assert_response :forbidden
  end

  # --- Moving cards ----------------------------------------------------

  def test_update_moves_a_card_to_another_column
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?

    put :update, :params => { :id => @issue.id, :status_id => target.id }, :format => :js

    assert_response :success
    assert_equal target.id, @issue.reload.status_id
    assert_not_nil @issue.expert_agile_data.position, 'the moved card is ranked'
  end

  def test_update_returns_the_card_and_fresh_column_counts
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?

    put :update, :params => { :id => @issue.id, :status_id => target.id }, :format => :js
    payload = JSON.parse(response.body)

    assert_equal @issue.id, payload['issueId']
    assert_includes payload['card'], "ea-card-#{@issue.id}"
    assert payload['columns'].is_a?(Array)
  end

  def test_a_card_redrawn_after_a_move_still_opens_the_context_menu
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?

    put :update, :params => { :id => @issue.id, :status_id => target.id }, :format => :js
    card = Nokogiri::HTML.fragment(JSON.parse(response.body)['card']).at_css('div.ea-card')

    assert_includes card['class'].split, 'hascontextmenu'
    assert card.at_css("input[type=checkbox][name='ids[]'][value='#{@issue.id}']"),
           'the redrawn card has no checkbox for the context menu to select'
  end

  def test_update_returns_counts_taken_after_the_move
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?
    origin = @issue.status_id

    query = ExpertAgileQuery.new(:name => 'Board', :project => @project)
    query.board_status_ids = [origin, target.id]
    query.visibility = Query::VISIBILITY_PUBLIC
    query.save!

    put :update, :params => { :id => @issue.id, :status_id => target.id,
                              :query_id => query.id }, :format => :js

    assert_response :success
    columns = JSON.parse(response.body)['columns']

    # Compared against a board built after the request, so the assertion does
    # not depend on how many issues the fixtures put in either column.
    fresh = ExpertAgileQuery.find(query.id)
    fresh.project = @project
    fresh.board_columns.each do |expected|
      reported = columns.detect { |c| c['id'] == expected.id }
      assert_equal expected.issue_count, reported['issue_count'],
                   "column #{expected.name} reports the board after the move"
    end
  end

  def test_update_rejects_a_status_the_workflow_forbids
    forbidden = forbidden_status_for(@issue)
    original = @issue.status_id
    assert_not_includes @issue.new_statuses_allowed_to(User.find(2)).map(&:id), forbidden.id

    put :update, :params => { :id => @issue.id, :status_id => forbidden.id }, :format => :js

    assert_response :unprocessable_entity
    assert_equal original, @issue.reload.status_id, 'a rejected move changes nothing'
    assert JSON.parse(response.body)['error'].present?
  end

  # A refusal that says only "not allowed" leaves a user guessing whether they
  # dropped the card in the wrong column, lack a permission, or hit a rule.
  def test_a_refused_move_says_which_transition_the_workflow_refused
    forbidden = forbidden_status_for(@issue)

    put :update, :params => { :id => @issue.id, :status_id => forbidden.id }, :format => :js

    assert_response :unprocessable_entity
    error = JSON.parse(response.body)['error']
    assert_includes error, @issue.tracker.name
    assert_includes error, @issue.status.name
    assert_includes error, forbidden.name
  end

  def test_a_refused_move_names_the_statuses_that_are_open
    forbidden = forbidden_status_for(@issue)
    open_now = @issue.new_statuses_allowed_to(User.find(2))
                     .reject { |status| status.id == @issue.status_id }

    put :update, :params => { :id => @issue.id, :status_id => forbidden.id }, :format => :js

    assert_response :unprocessable_entity
    hint = JSON.parse(response.body)['hint']
    assert hint.present?, 'a refusal has to say what is possible instead'
    open_now.each { |status| assert_includes hint, status.name }
    assert_not_includes hint, forbidden.name
  end

  # Only an administrator can change a workflow, and only for them does the page
  # open at all — offering it to anyone else is a dead end.
  def test_the_workflow_link_is_offered_to_administrators_only
    forbidden = forbidden_status_for(@issue)

    put :update, :params => { :id => @issue.id, :status_id => forbidden.id }, :format => :js
    assert_nil JSON.parse(response.body)['link']

    @request.session[:user_id] = 1
    put :update, :params => { :id => @issue.id, :status_id => forbidden.id }, :format => :js

    link = JSON.parse(response.body)['link']
    assert link.present?, 'an administrator gets a way into the workflow'
    assert_includes link['url'], "tracker_id=#{@issue.tracker_id}"
    assert link['label'].present?
  end

  # Redmine answers a request it will not serve with an empty body for every
  # format but HTML. The board reads every answer as JSON, so a refusal for lack
  # of a permission used to arrive as the generic "the move could not be saved"
  # and nothing else — indistinguishable from a bug, for the user and for
  # whoever they report it to.
  def test_a_move_refused_for_lack_of_permission_says_so
    @role.remove_permission!(:edit_expert_agile_board)

    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '' }, :format => :js

    assert_response :forbidden
    assert response.body.present?, 'a refusal the board cannot read tells the user nothing'
    assert JSON.parse(response.body)['error'].present?
  end

  # The same for the board's own refusals: an error with an empty message leaves
  # the board falling back to its generic wording.
  def test_every_refusal_carries_a_message
    forbidden = forbidden_status_for(@issue)

    put :update, :params => { :id => @issue.id, :status_id => forbidden.id }, :format => :js

    assert_response :unprocessable_entity
    assert JSON.parse(response.body)['error'].present?
  end

  # Redmine answers everything it refuses with an empty body for every format
  # but HTML, and the board reads every answer as JSON. Each of these used to
  # arrive as the generic "the move could not be saved" and told the user
  # nothing about which of them it was.
  def test_a_stale_csrf_token_says_the_session_is_gone
    ActionController::Base.allow_forgery_protection = true
    @request.env['HTTP_X_CSRF_TOKEN'] = 'not-the-token'

    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '' }, :format => :js

    assert_response :unprocessable_entity
    assert JSON.parse(response.body)['error'].present?,
           'a rejected token must not arrive as an empty body'
  ensure
    ActionController::Base.allow_forgery_protection = false
  end

  def test_a_missing_issue_says_so_rather_than_answering_with_nothing
    put :update, :params => { :id => 0, :prev_id => '', :next_id => '' }, :format => :js

    assert_response :not_found
    assert JSON.parse(response.body)['error'].present?
  end

  def test_an_issue_the_user_cannot_see_says_so
    @request.session[:user_id] = 7
    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '' }, :format => :js

    assert_includes [401, 403], response.status
    assert JSON.parse(response.body)['error'].present?
  end

  # The page carries the board's id, and the board can be deleted while that
  # page is still open. Which board is on screen only decides the cards the new
  # rank is measured against, so it is no reason to refuse the move.
  def test_a_move_survives_a_saved_board_that_has_been_deleted
    query = ExpertAgileQuery.create!(:name => 'Gone', :project => @project,
                                     :user => User.find(2),
                                     :visibility => Query::VISIBILITY_PRIVATE)
    id = query.id
    query.destroy

    put :update, :params => { :id => @issue.id, :query_id => id,
                              :prev_id => '', :next_id => '' }, :format => :js

    assert_response :success
  end

  # Anything unforeseen still has to reach the user as something they can act
  # on, not as Rails' HTML 500 page that the board cannot read.
  def test_an_unexpected_failure_is_answered_in_the_boards_own_shape
    ExpertAgileBoardsController.any_instance.stubs(:column_siblings)
                               .raises(RuntimeError, 'boom')

    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '' }, :format => :js

    assert_response :internal_server_error
    assert JSON.parse(response.body)['error'].present?
  end

  # A board is not one project: a parent project's board carries its
  # subprojects' issues, while the permission is checked where the issue lives.
  # The board used to decide draggability once, from the project it is shown in,
  # so a subproject card was offered for dragging and then bounced back with a
  # refusal the user could not read. A subproject that has not enabled the agile
  # module refuses even an administrator, because Redmine checks the module
  # before it checks who is asking.
  def subproject_without_the_agile_module
    sub = Project.generate!(:parent_id => @project.id, :is_public => true)
    sub.enabled_modules.where(:name => 'expert_agile').destroy_all
    sub
  end

  def test_a_card_from_a_project_without_the_module_is_not_offered_for_dragging
    sub = subproject_without_the_agile_module
    stray = Issue.generate!(:project_id => sub.id, :status_id => @issue.status_id)

    get :index, :params => { :project_id => @project.id }

    assert_response :success
    # A card the server will refuse must not be offered for dragging.
    assert_select "#ea-card-#{@issue.id}[data-movable='1']"
    assert_select "#ea-card-#{stray.id}[data-movable='0']"
  end

  def test_a_card_refused_because_of_its_own_project_names_that_project
    sub = subproject_without_the_agile_module
    stray = Issue.generate!(:project_id => sub.id, :status_id => @issue.status_id)

    put :update, :params => { :id => stray.id, :prev_id => '', :next_id => '' }, :format => :js

    assert_response :forbidden
    assert_includes JSON.parse(response.body)['error'], sub.name,
                    'the refusal has to say which project it is about'
  end

  # A parent project's board, in swimlanes by project. A move of a card that
  # lives in a subproject used to rebuild the board for that subproject alone,
  # so the header answered with one lane's count, and the session board was
  # replaced with a default one — which the next move from another lane
  # swapped back.
  def subproject_on_the_board
    sub = Project.generate!(:parent_id => @project.id, :is_public => true)
    sub.enable_module!(:expert_agile)
    Member.create!(:project => sub, :principal => User.find(2), :role_ids => [@role.id])
    sub
  end

  def reported_count(status_id)
    JSON.parse(response.body)['columns'].detect { |c| c['id'] == status_id }['issue_count']
  end

  def test_a_subproject_card_answers_with_the_parent_boards_counts
    sub = subproject_on_the_board
    lane = Issue.generate!(:project_id => sub.id, :status_id => @issue.status_id)

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'project' }
    assert_response :success
    shown = css_select(".ea-column-header[data-column-id='#{@issue.status_id}'] .ea-column-count").first.text.to_i
    assert_operator shown, :>, 1, 'the parent board must hold more than the one subproject card'

    put :update, :params => { :id => lane.id, :prev_id => '', :next_id => '',
                              :board_project_id => @project.id }, :format => :js

    assert_response :success
    assert_equal shown, reported_count(@issue.status_id),
                 'the header must keep the whole board, not the subproject lane'
  end

  def test_a_move_leaves_the_session_board_alone
    sub = subproject_on_the_board
    lane = Issue.generate!(:project_id => sub.id, :status_id => @issue.status_id)
    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'project' }
    before = session[ExpertAgileBoardsController::SESSION_KEY].deep_dup

    put :update, :params => { :id => lane.id, :prev_id => '', :next_id => '',
                              :board_project_id => @project.id }, :format => :js
    assert_response :success
    assert_equal before, session[ExpertAgileBoardsController::SESSION_KEY]

    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '',
                              :board_project_id => @project.id }, :format => :js
    assert_response :success
    assert_equal before, session[ExpertAgileBoardsController::SESSION_KEY]
  end

  # A crafted board id must not widen or narrow what the counts are taken over:
  # a project that does not contain the card is ignored.
  def test_a_board_project_that_does_not_contain_the_card_is_ignored
    unrelated = Project.find(2)

    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '',
                              :board_project_id => unrelated.id }, :format => :js

    assert_response :success
    expected = ExpertAgileQuery.new(:name => '_', :project => @project)
                               .board_columns.detect { |c| c.id == @issue.status_id }
    assert_equal expected.issue_count, reported_count(@issue.status_id)
  end

  # The global board is gated on a global permission; a move must not hand its
  # counts to a user who could not open it.
  def test_an_empty_board_project_needs_the_global_board_permission
    # Moving cards needs only the edit permission; opening the global board
    # needs the view permission globally. Without it, the empty id must not
    # hand out the global board's counts.
    Role.all.each { |role| role.remove_permission!(:view_expert_agile_board) }
    assert_not User.find(2).allowed_to?(:view_expert_agile_board, nil, :global => true)

    # Counted as the user making the move: visibility decides what a board holds.
    User.current = User.find(2)
    count = lambda do |project|
      ExpertAgileQuery.new(:name => '_', :project => project)
                      .board_columns.detect { |c| c.id == @issue.status_id }.issue_count
    end
    project_count = count.call(@project)
    global_count = count.call(nil)
    User.current = nil
    assert_not_equal project_count, global_count, 'the fixtures must tell the two boards apart'

    put :update, :params => { :id => @issue.id, :prev_id => '', :next_id => '',
                              :board_project_id => '' }, :format => :js

    assert_response :success
    assert_equal project_count, reported_count(@issue.status_id)
  end

  # The rank is computed from the neighbours the client names. An issue the
  # user cannot see must not be one of them.
  def test_a_neighbour_the_user_cannot_see_is_ignored
    hidden = 2.times.map do |n|
      Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id,
                      :is_private => true, :author_id => 1, :assigned_to_id => nil,
                      :subject => "Hidden #{n}")
    end
    @role.update!(:issues_visibility => 'default')
    @role.remove_permission!(:view_private_issues)
    hidden.each { |issue| assert_not issue.visible?(User.find(2)), 'the setup must hide the neighbours' }
    ExpertAgileData.create!(:issue_id => hidden[0].id, :position => 1000)
    ExpertAgileData.create!(:issue_id => hidden[1].id, :position => 1002)

    put :update, :params => { :id => @issue.id, :prev_id => hidden[0].id,
                              :next_id => hidden[1].id }, :format => :js

    assert_response :success
    assert_not_equal BigDecimal('1001'), @issue.reload.expert_agile_data.position,
                     'the rank must not be the midpoint of two issues the user cannot see'
  end

  def test_update_reorders_within_a_column_without_changing_status
    others = 2.times.map do
      Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id)
    end
    others.each_with_index do |issue, index|
      ExpertAgileData.create!(:issue_id => issue.id, :position => (index + 1) * 100)
    end

    put :update, :params => { :id => @issue.id,
                              :prev_id => others[0].id,
                              :next_id => others[1].id }, :format => :js

    assert_response :success
    position = @issue.reload.expert_agile_data.position
    assert_operator position, :>, others[0].reload.expert_agile_data.position
    assert_operator position, :<, others[1].reload.expert_agile_data.position
  end

  def test_update_reorders_within_a_column_of_cards_that_were_never_dragged
    # The column issues are created in holds nothing but unranked cards, so a
    # drop there has no two ranks to fall between. This is the board's normal
    # starting state, not an edge case.
    others = 2.times.map do
      Issue.generate!(:project_id => @project.id, :status_id => @issue.status_id)
    end
    assert others.none? { |issue| issue.expert_agile_data }, 'the neighbours start unranked'

    put :update, :params => { :id => @issue.id,
                              :prev_id => others[0].id,
                              :next_id => others[1].id }, :format => :js

    assert_response :success
    moved = [others[0], @issue, others[1]].map(&:id)
    assert_equal moved, Issue.where(:id => moved).sorted_by_rank.pluck(:id),
                 'the card stays where it was dropped'
    assert_nil others[1].reload.expert_agile_data,
               'cards below the drop point are left unranked'
  end

  def test_update_requires_the_edit_permission
    @role.remove_permission!(:edit_expert_agile_board)

    put :update, :params => { :id => @issue.id }, :format => :js

    assert_response :forbidden
  end

  def test_update_is_rejected_for_an_issue_the_user_cannot_edit
    # Issue#editable? is attributes_editable? OR notes_addable?, so both have to
    # go — dropping :edit_issues alone still leaves the issue "editable".
    @role.remove_permission!(:edit_issues, :add_issue_notes)

    put :update, :params => { :id => @issue.id }, :format => :js

    assert_response :forbidden
    assert JSON.parse(response.body)['error'].present?
  end

  # --- What a move may change --------------------------------------------

  # The workflow alone is not the whole rule: it also counts roles that may
  # only add issues, so a role with add_issues and add_issue_notes but no edit
  # permission is offered transitions. The issue form still refuses that role
  # a status change, and so must the board.
  def test_update_refuses_a_status_change_without_the_edit_permission
    @role.remove_permission!(:edit_issues, :edit_own_issues)
    @role.add_permission!(:add_issues, :add_issue_notes)
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?
    original = @issue.status_id

    put :update, :params => { :id => @issue.id, :status_id => target.id }, :format => :js

    assert_response :forbidden
    assert_equal l(:error_expert_agile_status_not_editable), JSON.parse(response.body)['error']
    assert_equal original, @issue.reload.status_id
  end

  # Reordering inside a column changes the board rank only, never a field of
  # the issue, so it stays open to anyone who may move cards on the board.
  def test_a_user_who_may_only_add_notes_can_still_reorder_a_column
    @role.remove_permission!(:edit_issues, :edit_own_issues)
    @role.add_permission!(:add_issue_notes)

    put :update, :params => { :id => @issue.id }, :format => :js

    assert_response :success
    assert_not_nil @issue.reload.expert_agile_data.position
  end

  def test_auto_assign_claims_an_unassigned_card
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :assigned_to_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?

    with_agile_settings('auto_assign_on_move' => '1') do
      put :update, :params => { :id => issue.id, :status_id => target.id }, :format => :js
    end

    assert_response :success
    assert_equal 2, issue.reload.assigned_to_id
  end

  # The board posts the drop column as status_id on every move, so a reorder
  # inside a column carries the card's own status. That is not a status change
  # and must not claim the card.
  def test_auto_assign_does_not_claim_a_card_that_was_only_reordered
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :assigned_to_id => nil)

    with_agile_settings('auto_assign_on_move' => '1') do
      put :update, :params => { :id => issue.id, :status_id => issue.status_id }, :format => :js
    end

    assert_response :success
    assert_nil issue.reload.assigned_to_id
  end

  # A workflow can make the assignee read-only for a role. The issue form
  # honours that, so claiming a card by moving it must not get round it.
  def test_auto_assign_honours_a_read_only_assignee
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :assigned_to_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?
    [issue.status_id, target.id].each do |status_id|
      WorkflowPermission.create!(:role_id => @role.id, :tracker_id => issue.tracker_id,
                                 :old_status_id => status_id,
                                 :field_name => 'assigned_to_id', :rule => 'readonly')
    end

    with_agile_settings('auto_assign_on_move' => '1') do
      put :update, :params => { :id => issue.id, :status_id => target.id }, :format => :js
    end

    assert_response :success
    assert_equal target.id, issue.reload.status_id, 'the move itself still happens'
    assert_nil issue.assigned_to_id
  end

  # --- WIP limits ------------------------------------------------------

  def test_wip_limit_does_not_block_a_move
    # Advisory only: the column reports the breach, the move still happens.
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?
    query = ExpertAgileQuery.new(:name => 'Board', :project => @project)
    query.board_status_ids = [@issue.status_id, target.id]
    query.wip_limits = { target.id => [nil, 0] }
    query.visibility = Query::VISIBILITY_PUBLIC
    query.save!

    put :update, :params => { :id => @issue.id, :status_id => target.id,
                              :query_id => query.id }, :format => :js

    assert_response :success
    assert_equal target.id, @issue.reload.status_id
    moved_column = JSON.parse(response.body)['columns'].detect { |c| c['id'] == target.id }
    assert moved_column['over_wip_limit'], 'the breach is reported back to the board'
  end

  # --- Drop preview ----------------------------------------------------

  def test_a_card_lists_the_columns_the_workflow_lets_it_into
    forbidden = forbidden_status_for(@issue)
    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_response :success
    expected = @issue.new_statuses_allowed_to(User.find(2)).map(&:id) | [@issue.status_id]
    assert_equal expected.sort, allowed_ids_on_card(@issue)
    assert_not_includes allowed_ids_on_card(@issue), forbidden.id
  end

  def test_a_card_always_lists_its_own_column
    # A reorder inside the column is a move the server accepts, so the card's
    # own column must never be marked blocked.
    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_includes allowed_ids_on_card(@issue), @issue.status_id
  end

  def test_statuses_that_are_not_on_the_board_are_not_listed
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?

    get :index, :params => board_with_statuses([@issue.status_id, target.id])

    assert_equal [@issue.status_id, target.id].sort, allowed_ids_on_card(@issue)
  end

  def test_an_author_only_transition_is_offered_on_the_authors_cards_only
    status = IssueStatus.create!(:name => 'Only for authors')
    WorkflowTransition.create!(:role_id => @role.id, :tracker_id => @issue.tracker_id,
                               :old_status_id => @issue.status_id, :new_status_id => status.id,
                               :author => true)
    theirs = Issue.generate!(:project_id => @project.id, :tracker_id => @issue.tracker_id,
                             :status_id => @issue.status_id, :author_id => 3)

    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_includes allowed_ids_on_card(@issue), status.id, 'user 2 wrote issue 1'
    assert_not_includes allowed_ids_on_card(theirs), status.id
  end

  def test_an_assignee_only_transition_is_offered_on_the_assignees_cards_only
    status = IssueStatus.create!(:name => 'Only for assignees')
    WorkflowTransition.create!(:role_id => @role.id, :tracker_id => @issue.tracker_id,
                               :old_status_id => @issue.status_id, :new_status_id => status.id,
                               :assignee => true)
    mine = Issue.generate!(:project_id => @project.id, :tracker_id => @issue.tracker_id,
                           :status_id => @issue.status_id, :author_id => 3, :assigned_to_id => 2)
    theirs = Issue.generate!(:project_id => @project.id, :tracker_id => @issue.tracker_id,
                             :status_id => @issue.status_id, :author_id => 3, :assigned_to_id => 3)

    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_includes allowed_ids_on_card(mine), status.id
    assert_not_includes allowed_ids_on_card(theirs), status.id
  end

  def test_a_parent_with_an_open_subtask_is_not_offered_closed_columns
    Issue.generate!(:project_id => @project.id, :parent_issue_id => @issue.id)
    closed = IssueStatus.where(:is_closed => true).pluck(:id)
    assert closed.any?

    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_empty allowed_ids_on_card(@issue.reload) & closed
  end

  def test_an_issue_the_user_may_not_edit_is_not_offered_for_dragging
    # Not even a reorder: the server refuses every move of it, so a card that
    # could be picked up would only ever be put back.
    @role.remove_permission!(:edit_issues, :edit_own_issues, :add_issue_notes)

    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_select "#ea-card-#{@issue.id}[data-movable='0']"
    assert_select "#ea-card-#{@issue.id}[data-allowed-status-ids]", 0
  end

  def test_an_assignee_only_transition_is_offered_to_members_of_the_assigned_group
    status = IssueStatus.create!(:name => 'Only for the team')
    WorkflowTransition.create!(:role_id => @role.id, :tracker_id => @issue.tracker_id,
                               :old_status_id => @issue.status_id, :new_status_id => status.id,
                               :assignee => true)
    group = Group.generate!
    group.users << User.find(2)
    Member.create!(:project => @project, :principal => group, :role_ids => [@role.id])
    with_settings :issue_group_assignment => '1' do
      ours = Issue.generate!(:project_id => @project.id, :tracker_id => @issue.tracker_id,
                             :status_id => @issue.status_id, :author_id => 3, :assigned_to_id => group.id)
      theirs = Issue.generate!(:project_id => @project.id, :tracker_id => @issue.tracker_id,
                               :status_id => @issue.status_id, :author_id => 3, :assigned_to_id => 3)

      get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

      assert_includes allowed_ids_on_card(ours), status.id
      assert_not_includes allowed_ids_on_card(theirs), status.id
    end
  end

  def test_a_card_that_cannot_be_moved_carries_no_list
    sub = Project.generate!(:parent_id => @project.id, :is_public => true)
    stray = Issue.generate!(:project_id => sub.id, :status_id => @issue.status_id)

    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_select "#ea-card-#{stray.id}[data-movable='0']"
    assert_select "#ea-card-#{stray.id}[data-allowed-status-ids]", 0
  end

  def test_a_card_the_user_may_not_change_the_status_of_lists_its_own_column_only
    # Notes only: the server still accepts a reorder, never a status change.
    @role.remove_permission!(:edit_issues, :edit_own_issues)
    @role.add_permission!(:add_issues, :add_issue_notes)

    get :index, :params => board_with_statuses(IssueStatus.pluck(:id))

    assert_equal [@issue.status_id], allowed_ids_on_card(@issue)
  end

  def test_a_moved_card_comes_back_with_the_list_for_its_new_status
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?

    put :update, :params => { :id => @issue.id, :status_id => target.id }, :format => :js

    assert_response :success
    card = Nokogiri::HTML.fragment(JSON.parse(response.body)['card']).at_css('.ea-card')
    listed = card['data-allowed-status-ids'].split(',').map(&:to_i)
    assert_includes listed, target.id
    expected = @issue.reload.new_statuses_allowed_to(User.find(2)).map(&:id) | [target.id]
    assert_equal (expected & ExpertAgileQuery.new(:project => @project).board_columns.map(&:id)).sort,
                 listed.sort
  end

  def test_a_status_change_something_else_undid_is_refused_not_reported_saved
    target = allowed_status_for(@issue)
    skip 'workflow offers no other status' if target.nil?
    # A save that passes without the status reaching the database — what a
    # callback from another plugin putting the old status back looks like.
    Issue.any_instance.stubs(:save).returns(true)

    put :update, :params => { :id => @issue.id, :status_id => target.id }, :format => :js

    assert_response :unprocessable_entity
    error = JSON.parse(response.body)['error']
    assert_includes error, target.name
    assert_includes error, @issue.status.name
    assert_not_equal target.id, @issue.reload.status_id
  end

  # --- Swimlanes -------------------------------------------------------

  def test_a_lane_band_carries_the_lane_its_cells_carry
    issue = Issue.generate!(:project_id => @project.id, :category_id => 1)

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'category' }

    assert_response :success
    assert_select 'tr.ea-swimlane-title[data-swimlane-id=?]', '1'
    assert_select 'tr.ea-swimlane-title[data-swimlane-id=?] .ea-swimlane-points', '1'
    assert_select "td.ea-cell[data-swimlane-id='1'] #ea-card-#{issue.id}"
  end

  def test_the_board_tells_its_script_what_the_lanes_are_grouped_by
    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'tracker' }

    config = JSON.parse(css_select('script#ea-board-data').first.text)
    assert_equal 'tracker', config['swimlaneField']
    assert_includes config['labels']['laneBlocked'], l(:field_tracker)
  end

  def test_the_board_tells_its_script_which_lanes_take_a_card
    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'category' }
    assert JSON.parse(css_select('script#ea-board-data').first.text)['swimlaneWritable']

    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'tracker' }
    assert_not JSON.parse(css_select('script#ea-board-data').first.text)['swimlaneWritable']
  end

  # Issue #37: a drop into another lane saved its status change and ignored
  # the lane, so the card was drawn in a lane the database never put it in.
  def test_a_drop_into_another_lane_writes_the_field_with_the_status_change
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :category_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?

    put :update, :params => { :id => issue.id, :status_id => target.id,
                              :swimlane_field => 'category', :swimlane_id => '1' }, :format => :js

    assert_response :success
    assert_equal '1', JSON.parse(response.body)['swimlaneId']
    issue.reload
    assert_equal target.id, issue.status_id
    assert_equal 1, issue.category_id
    changed = issue.journals.last.details.map(&:prop_key)
    assert_includes changed, 'category_id', 'the lane change is in the issue history'
    assert_includes changed, 'status_id'
  end

  def test_a_drop_into_the_none_lane_clears_the_field
    issue = Issue.generate!(:project_id => @project.id, :category_id => 1)

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'category', :swimlane_id => '' }, :format => :js

    assert_response :success
    assert_equal '', JSON.parse(response.body)['swimlaneId']
    assert_nil issue.reload.category_id
  end

  def test_a_drop_into_an_assignee_lane_hands_the_card_over
    issue = Issue.generate!(:project_id => @project.id, :assigned_to_id => 2)

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'assigned_to', :swimlane_id => '3' }, :format => :js

    assert_response :success
    assert_equal 3, issue.reload.assigned_to_id
  end

  # Dropping into the unassigned lane says who the card belongs to: nobody.
  # Claiming it on the way would overrule the user.
  def test_a_drop_into_the_unassigned_lane_is_not_claimed
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :assigned_to_id => 3)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?

    with_agile_settings('auto_assign_on_move' => '1') do
      put :update, :params => { :id => issue.id, :status_id => target.id,
                                :swimlane_field => 'assigned_to', :swimlane_id => '' }, :format => :js
    end

    assert_response :success
    assert_nil issue.reload.assigned_to_id
  end

  def test_a_drop_into_a_lane_of_a_field_a_drag_may_not_set_is_refused_by_name
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?

    put :update, :params => { :id => issue.id, :status_id => target.id,
                              :swimlane_field => 'tracker', :swimlane_id => '2' }, :format => :js

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body)['error'], l(:field_tracker)
    issue.reload
    assert_equal 1, issue.tracker_id
    assert_equal 1, issue.status_id, 'the status change is refused with the lane'
  end

  def test_a_lane_of_a_field_that_is_not_a_swimlane_is_refused
    put :update, :params => { :id => @issue.id, :status_id => @issue.status_id,
                              :swimlane_field => 'due_date', :swimlane_id => '2026-01-01' }, :format => :js

    assert_response :unprocessable_entity
  end

  # The issue form's rule: a field the workflow makes read-only for this role
  # cannot be set by dragging either. Core asks the workflow with the issue's
  # current status, and the move sets the new status before it writes the
  # lane, so the rules of the status the card is dropped into apply, as on the
  # issue form. Read-only in the target status alone is therefore enough.
  def test_a_lane_whose_field_is_read_only_in_the_new_status_is_refused_with_its_status_change
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :category_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?
    WorkflowPermission.create!(:role_id => @role.id, :tracker_id => issue.tracker_id,
                               :old_status_id => target.id,
                               :field_name => 'category_id', :rule => 'readonly')

    put :update, :params => { :id => issue.id, :status_id => target.id,
                              :swimlane_field => 'category', :swimlane_id => '1' }, :format => :js

    assert_response :forbidden
    assert_includes JSON.parse(response.body)['error'], l(:field_category)
    issue.reload
    assert_nil issue.category_id
    assert_equal 1, issue.status_id
  end

  # The other half: read-only only in the status the card leaves does not
  # stop a drop that also moves it to a status where the field is editable.
  def test_a_lane_whose_field_is_read_only_only_in_the_old_status_is_written
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :category_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?
    WorkflowPermission.create!(:role_id => @role.id, :tracker_id => issue.tracker_id,
                               :old_status_id => issue.status_id,
                               :field_name => 'category_id', :rule => 'readonly')

    put :update, :params => { :id => issue.id, :status_id => target.id,
                              :swimlane_field => 'category', :swimlane_id => '1' }, :format => :js

    assert_response :success
    issue.reload
    assert_equal 1, issue.category_id
    assert_equal target.id, issue.status_id
  end

  def test_a_drop_into_a_priority_lane_sets_the_priority
    issue = Issue.generate!(:project_id => @project.id, :priority_id => 5)

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'priority', :swimlane_id => '7' }, :format => :js

    assert_response :success
    assert_equal '7', JSON.parse(response.body)['swimlaneId']
    assert_equal 7, issue.reload.priority_id
  end

  # --- Epic lanes ------------------------------------------------------

  def epic_lane_fixture
    epic_a = Issue.generate!(:project => @project, :tracker_id => 2, :subject => 'Epic A')
    epic_b = Issue.generate!(:project => @project, :tracker_id => 2, :subject => 'Epic B')
    story = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => epic_a.id)
    [epic_a, epic_b, story]
  end

  def test_the_epic_is_offered_as_a_swimlane_while_epics_are_on
    with_agile_settings('epic_tracker_ids' => ['2']) do
      assert_includes ExpertAgileQuery.new(:project => @project).groupable_columns.map(&:name), :epic
    end
    with_agile_settings('epic_tracker_ids' => '') do
      assert_not_includes ExpertAgileQuery.new(:project => @project).groupable_columns.map(&:name), :epic
    end
  end

  def test_the_board_groups_cards_into_a_lane_per_epic
    epic_a, epic_b, story = epic_lane_fixture
    subtask = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => story.id)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'epic' }
    end

    assert_response :success
    assert_select "tr.ea-swimlane-title[data-swimlane-id=?] a[href=?]", epic_a.id.to_s, "/issues/#{epic_a.id}"
    assert_select "td[data-swimlane-id=?] #ea-card-#{story.id}", epic_a.id.to_s
    assert_select "td[data-swimlane-id=?] #ea-card-#{subtask.id}", epic_a.id.to_s
    assert_select "tr.ea-swimlane-title[data-swimlane-id=?]", epic_b.id.to_s, false # no card, no lane
    assert_select "td[data-swimlane-id=''] #ea-card-#{@issue.id}"
  end

  def test_a_drop_into_another_epic_lane_moves_the_story
    _epic_a, epic_b, story = epic_lane_fixture

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => story.id, :status_id => story.status_id,
                                :swimlane_field => 'epic', :swimlane_id => epic_b.id.to_s }, :format => :js
    end

    assert_response :success
    assert_equal epic_b.id.to_s, JSON.parse(response.body)['swimlaneId']
    assert_equal epic_b.id, story.reload.parent_id
    assert_includes story.journals.last.details.map(&:prop_key), 'parent_id'
  end

  def test_the_epic_a_card_leaves_gets_its_progress_even_without_cards_left
    epic_a, epic_b, story = epic_lane_fixture

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => story.id, :status_id => story.status_id,
                                :swimlane_field => 'epic', :swimlane_id => epic_b.id.to_s }, :format => :js
    end

    assert_response :success
    lane = JSON.parse(response.body)['lanes'].detect { |entry| entry['id'] == epic_a.id.to_s }
    assert lane, 'the lane the story left is answered for'
    assert_equal 0, lane['issue_count']
    assert_equal l(:label_expert_agile_epic_progress_issues, :closed => 0, :total => 0), lane['progress']['title']
  end

  def test_a_drop_into_the_none_lane_takes_the_story_out_of_its_epic
    _epic_a, _epic_b, story = epic_lane_fixture

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => story.id, :status_id => story.status_id,
                                :swimlane_field => 'epic', :swimlane_id => '' }, :format => :js
    end

    assert_response :success
    assert_nil story.reload.parent_id
  end

  def test_a_story_subtask_is_not_torn_out_of_its_story
    _epic_a, epic_b, story = epic_lane_fixture
    subtask = Issue.generate!(:project => @project, :tracker_id => 1, :parent_issue_id => story.id)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => subtask.id, :status_id => subtask.status_id,
                                :swimlane_field => 'epic', :swimlane_id => epic_b.id.to_s }, :format => :js
    end

    assert_response :unprocessable_entity
    assert_equal l(:error_expert_agile_epic_lane_subtask), JSON.parse(response.body)['error']
    assert_equal story.id, subtask.reload.parent_id
  end

  def test_an_epic_is_not_dropped_into_another_epic
    epic_a, epic_b, _story = epic_lane_fixture

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => epic_a.id, :status_id => epic_a.status_id,
                                :swimlane_field => 'epic', :swimlane_id => epic_b.id.to_s }, :format => :js
    end

    assert_response :unprocessable_entity
    assert_nil epic_a.reload.parent_id
  end

  # A crafted lane id must not hang the story under an ordinary issue:
  # Redmine's parent rules alone would accept it.
  def test_a_lane_id_that_is_no_epic_is_refused
    _epic_a, _epic_b, story = epic_lane_fixture
    plain = Issue.generate!(:project => @project, :tracker_id => 1)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => story.id, :status_id => story.status_id,
                                :swimlane_field => 'epic', :swimlane_id => plain.id.to_s }, :format => :js
    end

    assert_response :unprocessable_entity
    assert_equal l(:error_expert_agile_epic_lane_not_an_epic), JSON.parse(response.body)['error']
    assert_not_equal plain.id, story.reload.parent_id
  end

  def test_an_epic_lane_needs_the_right_to_manage_subtasks
    _epic_a, epic_b, story = epic_lane_fixture
    @role.remove_permission!(:manage_subtasks)

    with_agile_settings('epic_tracker_ids' => ['2']) do
      put :update, :params => { :id => story.id, :status_id => story.status_id,
                                :swimlane_field => 'epic', :swimlane_id => epic_b.id.to_s }, :format => :js
    end

    assert_response :forbidden
    assert_not_equal epic_b.id, story.reload.parent_id
  end

  def test_a_drop_into_a_version_lane_plans_the_card
    issue = Issue.generate!(:project_id => @project.id, :fixed_version_id => nil)
    open_version = Version.find(3)
    assert_equal 'open', open_version.status

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'fixed_version', :swimlane_id => open_version.id.to_s }, :format => :js

    assert_response :success
    assert_equal open_version.id, issue.reload.fixed_version_id
  end

  def test_a_drop_into_a_version_shared_from_another_project_plans_the_card
    issue = Issue.generate!(:project_id => @project.id, :fixed_version_id => nil)
    shared = Version.find(4)
    assert_not_equal @project.id, shared.project_id
    assert_includes @project.shared_versions, shared

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'fixed_version', :swimlane_id => shared.id.to_s }, :format => :js

    assert_response :success
    assert_equal shared.id, issue.reload.fixed_version_id
  end

  # A closed version is not one an issue may be planned into. The status
  # change that came with the drop is refused with it.
  def test_a_drop_into_a_closed_version_lane_is_refused_with_its_status_change
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :fixed_version_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?
    closed = Version.find(1)
    assert_equal 'closed', closed.status

    put :update, :params => { :id => issue.id, :status_id => target.id,
                              :swimlane_field => 'fixed_version', :swimlane_id => closed.id.to_s }, :format => :js

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body)['error'], l(:field_fixed_version)
    issue.reload
    assert_nil issue.fixed_version_id
    assert_equal 1, issue.status_id
  end

  def test_a_drop_into_a_version_of_an_unrelated_project_is_refused
    issue = Issue.generate!(:project_id => @project.id, :fixed_version_id => nil)
    foreign = Version.find(5)
    assert_not_includes @project.shared_versions, foreign

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'fixed_version', :swimlane_id => foreign.id.to_s }, :format => :js

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body)['error'], l(:field_fixed_version)
    assert_nil issue.reload.fixed_version_id
  end

  # Whether the value fits the issue is the issue's own validation.
  def test_a_lane_value_the_issue_may_not_take_is_refused_with_the_reason
    issue = Issue.generate!(:project_id => @project.id, :category_id => nil)
    foreign = IssueCategory.where.not(:project_id => @project.id).first

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'category', :swimlane_id => foreign.id.to_s }, :format => :js

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body)['error'], l(:field_category)
    assert_nil issue.reload.category_id
  end

  # A before_save callback that puts the old value back changes the issue in
  # memory as well as in the database, so the two agree and only the lane the
  # card was dropped into tells that the drop did not land.
  #
  # The callback is a method named by a symbol, not a proc: Rails 6.1
  # (Redmine 5.1) identifies a proc callback by its object_id, so
  # skip_callback cannot find it again, and it would stay on Issue for every
  # later test.
  def test_a_lane_a_callback_put_back_is_refused_not_reported_saved
    issue = Issue.generate!(:project_id => @project.id, :category_id => nil)
    Issue.send(:define_method, :expert_agile_test_revert_category) { self.category_id = category_id_was }
    Issue.set_callback(:save, :before, :expert_agile_test_revert_category)
    begin
      put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                                :swimlane_field => 'category', :swimlane_id => '1' }, :format => :js
    ensure
      Issue.skip_callback(:save, :before, :expert_agile_test_revert_category)
      Issue.send(:remove_method, :expert_agile_test_revert_category)
    end

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body)['error'], l(:field_category)
    assert_nil issue.reload.category_id
  end

  def test_a_lane_change_something_else_undid_is_refused_not_reported_saved
    issue = Issue.generate!(:project_id => @project.id, :category_id => nil)
    Issue.any_instance.stubs(:save).returns(true)

    put :update, :params => { :id => issue.id, :status_id => issue.status_id,
                              :swimlane_field => 'category', :swimlane_id => '1' }, :format => :js

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body)['error'], l(:field_category)
    assert_nil issue.reload.category_id
  end

  def test_a_move_answers_with_the_lanes_on_screen
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :category_id => 1)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?
    # The board on screen, which the move rebuilds from the session.
    get :index, :params => { :project_id => @project.id, :set_filter => '1', :group_by => 'category' }

    put :update, :params => { :id => issue.id, :status_id => target.id,
                              :swimlane_field => 'category' }, :format => :js

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal '1', payload['swimlaneId']

    board = ExpertAgileQuery.new(:name => '_', :project => @project)
    board.group_by = 'category'
    expected = board.swimlanes.map do |lane|
      board.swimlane_totals(lane).merge(:id => board.swimlane_dom_id(lane)).stringify_keys
    end
    assert_equal expected, payload['lanes']
  end

  def test_a_move_on_an_ungrouped_board_carries_no_lanes
    put :update, :params => { :id => @issue.id, :status_id => @issue.status_id }, :format => :js

    assert_response :success
    payload = JSON.parse(response.body)
    assert_not payload.key?('lanes')
    assert_not payload.key?('swimlaneId')
  end

  def test_a_field_that_is_not_a_swimlane_answers_without_lanes
    put :update, :params => { :id => @issue.id, :status_id => @issue.status_id,
                              :swimlane_field => 'due_date' }, :format => :js

    assert_response :success
    assert_not JSON.parse(response.body).key?('lanes')
  end

  # Moving can change the lane without the card leaving its own: claiming it
  # on a board grouped by assignee puts it in the claimer's lane.
  def test_a_claimed_card_reports_the_lane_it_now_belongs_to
    issue = Issue.generate!(:project_id => @project.id, :tracker_id => 1, :status_id => 1,
                            :assigned_to_id => nil)
    target = allowed_status_for(issue)
    skip 'workflow offers no other status' if target.nil?

    with_agile_settings('auto_assign_on_move' => '1') do
      put :update, :params => { :id => issue.id, :status_id => target.id,
                                :swimlane_field => 'assigned_to' }, :format => :js
    end

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal '2', payload['swimlaneId']
    assert(payload['lanes'].any? { |lane| lane['id'] == '2' })
  end

  # --- Tooltip ---------------------------------------------------------

  def test_issue_tooltip
    get :issue_tooltip, :params => { :id => @issue.id }

    assert_response :success
    assert_select 'div.ea-tooltip'
  end

  private

  def board_with_statuses(status_ids)
    { :project_id => @project.id, :set_filter => '1', :board_status_ids => status_ids.map(&:to_s) }
  end

  def allowed_ids_on_card(issue)
    card = css_select("#ea-card-#{issue.id}").first
    assert card, "card ##{issue.id} is on the board"
    card['data-allowed-status-ids'].to_s.split(',').map(&:to_i).sort
  end

  def allowed_status_for(issue)
    issue.new_statuses_allowed_to(User.find(2)).detect { |status| status.id != issue.status_id }
  end

  # A status no workflow transition mentions, so it can never be reached.
  # Picking "some status the role happens not to have" is not deterministic —
  # a Manager role may well be allowed every status in the fixtures, and the
  # test would quietly skip exactly the behaviour it exists to prove.
  def forbidden_status_for(_issue)
    IssueStatus.create!(:name => 'Unreachable by workflow')
  end
end
