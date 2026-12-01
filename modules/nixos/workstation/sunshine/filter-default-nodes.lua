SimpleEventHook {
  name = "sunshine/filter-default-nodes",
  before = {
    "default-nodes/find-selected-default-node",
    "default-nodes/find-stored-default-node",
    "default-nodes/find-best-default-node",
  },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-default-node" },
    },
  },
  execute = function (event)
    local available_nodes = event:get_data ("available-nodes")
    available_nodes = available_nodes and available_nodes:parse ()
    if not available_nodes then
      return
    end

    local filtered_nodes = {}
    local selected_node = event:get_data ("selected-node")
    local selected_node_excluded = false
    for _, node_props in ipairs (available_nodes) do
      if tostring (node_props ["sunshine.exclude-default"]) == "true" then
        selected_node_excluded = selected_node_excluded or
            node_props ["node.name"] == selected_node
      else
        table.insert (filtered_nodes, Json.Object (node_props))
      end
    end

    event:set_data ("available-nodes", Json.Array (filtered_nodes))
    if selected_node_excluded then
      event:set_data ("selected-node", nil)
      event:set_data ("selected-node-priority", nil)
      event:set_data ("selected-route-priority", nil)
    end
  end
}:register ()
