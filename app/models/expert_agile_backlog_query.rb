# The backlog planner: an unplanned backlog plus one lane per container.
#
# Parameterised over the container kind rather than duplicated per kind:
# everything that actually differs between planning into a sprint and planning
# into a version is isolated in the four small methods at the bottom of this
# class.
class ExpertAgileBacklogQuery < ExpertAgileQuery
  # Reading a saved backlog needs the backlog permission, not the board one it
  # would otherwise inherit — the two are separate project modules, so a project
  # may well have one without the other.
  self.view_permission = :view_expert_agile_backlog

  # STI guard for our own listings, as on the board and the charts.
  scope :only_backlogs, -> { where(:type => name) }

  CONTAINER_SPRINT = 'sprint'.freeze
  CONTAINER_VERSION = 'version'.freeze
  CONTAINER_EPIC = 'epic'.freeze
  CONTAINER_TYPES = [CONTAINER_SPRINT, CONTAINER_VERSION, CONTAINER_EPIC].freeze

  # Epics are a container only while some tracker is an epic tracker; a
  # backlog saved for epics falls back to sprints once they are switched off.
  def self.container_types
    RedmineExpertAgile::Epics.enabled? ? CONTAINER_TYPES : CONTAINER_TYPES - [CONTAINER_EPIC]
  end

  # Which containers are being planned into, whether as columns or as a
  # list, and whether sprint lanes carry their description, is display state
  # like any other panel setting, so it has to survive a request the same way.
  def self.session_option_keys
    super + [:container_type, :planner_layout, :sprint_descriptions]
  end

  def container_type
    value = options[:container_type].to_s
    self.class.container_types.include?(value) ? value : CONTAINER_SPRINT
  end

  def container_type=(value)
    options[:container_type] = self.class.container_types.include?(value.to_s) ? value.to_s : CONTAINER_SPRINT
  end

  def sprints?
    container_type == CONTAINER_SPRINT
  end

  def epics?
    container_type == CONTAINER_EPIC
  end

  LAYOUT_COLUMNS = 'columns'.freeze
  LAYOUT_LIST = 'list'.freeze

  # Lanes side by side, or one under the other with a row per issue. A
  # planner that never chose follows the plugin setting, so changing that
  # setting reaches every planner nobody has set up otherwise.
  def planner_layout
    value = options[:planner_layout].to_s
    RedmineExpertAgile::PLANNER_LAYOUTS.include?(value) ? value : RedmineExpertAgile.planner_default_layout
  end

  # Anything but a known layout leaves the planner as it was.
  def planner_layout=(value)
    value = value.to_s
    options[:planner_layout] = value if RedmineExpertAgile::PLANNER_LAYOUTS.include?(value)
  end

  def list_layout?
    planner_layout == LAYOUT_LIST
  end

  # Whether a sprint lane shows the sprint's description under its header.
  # Off unless switched on: a description can run to several lines, and a
  # planner saved before the option existed keeps its lanes as they were.
  def sprint_descriptions?
    options[:sprint_descriptions].to_s == '1'
  end

  def sprint_descriptions=(value)
    options[:sprint_descriptions] = value.to_s == '1' ? '1' : '0'
  end

  # The lanes in the order they are drawn. As columns the backlog leads, as
  # the source cards are taken from; as a list it closes the page, below the
  # sprints a planning session works through. nil stands for the backlog.
  def lanes
    list_layout? ? containers + [nil] : [nil] + containers
  end

  # The epic panel beside the sprint and version lanes: the open epics the
  # planner's issues may belong to. Not on the epics tab, whose lanes are
  # the epics already.
  def epic_panel?
    !epics? && panel_epics.any?
  end

  # Open epics of the project and its subprojects that the user may see, by
  # subject — the epics tab's lanes without the epic filter, which on this
  # panel is what an entry sets rather than what narrows the list.
  def panel_epics
    @panel_epics ||= if project && RedmineExpertAgile::Epics.enabled?
                       # With the tracker: every entry names it in its title.
                       open_epics_scope.includes(:tracker).order(:subject).to_a
                     else
                       []
                     end
  end

  # Resolves an id from the request to an epic of the panel. Anything else —
  # a closed epic, one from an unrelated project, one the user may not see,
  # an issue that is no epic — is nil, so a crafted id cannot hang a card
  # under it.
  def panel_epic_for(id)
    return nil if id.blank?

    panel_epics.detect { |epic| epic.id.to_s == id.to_s }
  end

  # The epics whose progress the page shows, answered in one query: the
  # epics tab's lanes, or the panel's epics.
  def epics_on_screen
    if epics?
      containers
    else
      epic_panel? ? panel_epics : []
    end
  end

  # Whether an issue still passes the planner's filters, after a change made
  # it from the planner. One that no longer does leaves the screen.
  def shows_issue?(issue)
    epic_filtered(base_scope).where(:id => issue.id).exists?
  end

  # The planner's own part of the options panel. Redmine's build_from_params
  # covers filters, card fields and sorting; the inherited implementation covers
  # colouring and the avatar. The container kind, the layout and the sprint
  # descriptions are left.
  #
  # The board settings the parent also reads — status columns, WIP limits — are
  # inert here: the panel never offers them and `planning_scope` ignores where an
  # issue sits in the workflow.
  def apply_board_params(params)
    super
    self.container_type = params[:container_type] if params[:container_type].present?
    self.planner_layout = params[:planner_layout] if params[:planner_layout].present?
    self.sprint_descriptions = params[:sprint_descriptions] if params.key?(:sprint_descriptions)
    self
  end

  # The lanes to plan into, in planning order.
  def containers
    @containers ||= if sprints?
                      available_sprints
                    elsif epics?
                      available_epics
                    else
                      available_versions
                    end
  end

  # Issues already planned into one container, in board rank order.
  def issues_for(container)
    return [] if container.nil?

    planned_scope(container).sorted_by_rank.limit(RedmineExpertAgile.board_items_limit).to_a
  end

  # Everything not planned into any container yet.
  def backlog_issues(term = nil)
    scope = unplanned_scope
    scope = filter_by_term(scope, term) if term.present?
    scope.sorted_by_rank.limit(RedmineExpertAgile.board_items_limit).to_a
  end

  # Aggregates shown in a lane header.
  def totals_for(container)
    scope = container.nil? ? unplanned_scope : planned_scope(container)
    {
      :issue_count => scope.count,
      :estimated_hours => scope.sum(:estimated_hours),
      :story_points => ExpertAgileData.where(:issue_id => scope.select(:id)).sum(:story_points)
    }
  end

  # The scope a planning move ranks within, used when a rebalance is needed.
  def siblings_for(container)
    container.nil? ? unplanned_scope.sorted_by_rank : planned_scope(container).sorted_by_rank
  end

  # Resolves an id from the request to a container this project may plan into.
  # Returning nil for anything else is what keeps a crafted id from moving an
  # issue into a sprint of an unrelated project.
  def container_for(id)
    return nil if id.blank?

    containers.detect { |container| container.id.to_s == id.to_s }
  end

  private

  # The planner ignores the board's status columns: an issue is planned
  # regardless of where it sits in the workflow. Epics are left out of the
  # cards like on the board (hide_epics, on unless switched off): the epic
  # panel lists them, and as cards they would stand there twice.
  def planning_scope
    epic_filtered(base_scope).eager_load(:status, :tracker, :priority, :assigned_to, :expert_agile_data)
  end

  def filter_by_term(scope, term)
    if term.to_s =~ /\A#?(\d+)\z/
      scope.where(:id => Regexp.last_match(1))
    else
      # % and _ in the term are literal characters, not wildcards.
      pattern = "%#{Issue.sanitize_sql_like(term.to_s.downcase)}%"
      scope.where("LOWER(#{Issue.table_name}.subject) LIKE ?", pattern)
    end
  end

  # --- The only container-specific parts ------------------------------

  def available_sprints
    project ? project.shared_expert_agile_sprints.available.sorted.to_a : []
  end

  def available_versions
    project ? project.shared_versions.open.sorted.to_a : []
  end

  # Open epics of the project and its subprojects that the user may see, by
  # subject. Planning into an epic makes the issue its subtask, so an epic
  # from elsewhere is refused by the issue's own validation if it must be.
  def available_epics
    return [] unless project

    epic_lanes_filtered(open_epics_scope).order(:subject).to_a
  end

  def open_epics_scope
    RedmineExpertAgile::Epics.open_scope(project)
  end

  # The epic filter decides the lanes as well as the cards: filtered to some
  # epics, the planner shows their lanes and those of epics nested in them,
  # filtered away from some epics it drops those lanes, since nothing in them
  # could match. "Any epic" and "no epic" keep every lane, which are then
  # the drop targets for planning the issues without one.
  def epic_lanes_filtered(scope)
    operator = operator_for('expert_agile_epic_id')
    return scope unless %w(= !).include?(operator)

    epic_ids = expert_agile_visible_epic_ids(values_for('expert_agile_epic_id'))
    if epic_ids.empty?
      operator == '=' ? scope.none : scope
    else
      ids = epic_ids.join(',')
      lanes = "#{Issue.table_name}.id IN (#{ids}) OR #{expert_agile_below_epics_sql(ids)}"
      operator == '=' ? scope.where(lanes) : scope.where.not(lanes)
    end
  end

  # Planning into epics moves stories: issues straight under an epic, or
  # under nothing. A story's subtasks follow their story, and the epics are
  # the lanes, so neither is a card here.
  def epic_planning_scope
    planning_scope.where.not(:tracker_id => RedmineExpertAgile::Epics.tracker_ids)
  end

  def planned_scope(container)
    if epics?
      epic_planning_scope.where(:parent_id => container.id)
    elsif sprints?
      planning_scope.joins(:expert_agile_data)
                    .where(ExpertAgileData.table_name => { :sprint_id => container.id })
    else
      planning_scope.where(:fixed_version_id => container.id)
    end
  end

  def unplanned_scope
    if epics?
      epic_planning_scope.where(:parent_id => nil)
    elsif sprints?
      planning_scope.where(
        "#{Issue.table_name}.id NOT IN (SELECT issue_id FROM #{ExpertAgileData.table_name} " \
        'WHERE sprint_id IS NOT NULL)'
      )
    else
      planning_scope.where(:fixed_version_id => nil)
    end
  end
end
