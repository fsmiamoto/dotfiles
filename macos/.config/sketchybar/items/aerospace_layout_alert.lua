local colors = require("colors")

local function add_layout_indicator()
	local indicator = sbar.add("item", "aerospace.layout_indicator", {
		drawing = false,
		updates = true,
		icon = {
			string = "≋",
			font = "0xProto Nerd Font:Mono:14.0",
			color = colors.white,
			padding_left = 5,
			padding_right = 4,
		},
		label = { drawing = false },
		click_script = "aerospace layout --root h_tiles && sketchybar --trigger aerospace_layout_change",
	})

	local update_id = 0
	local function update()
		update_id = update_id + 1
		local this_update = update_id

		sbar.exec([[
			ws="$(aerospace list-workspaces --focused 2>/dev/null | head -n 1)"
			[ -n "$ws" ] || exit 0
			aerospace list-windows --workspace "$ws" \
				--format '%{workspace-root-container-layout}' 2>/dev/null | head -n 1
		]], function(result)
			if this_update ~= update_id then
				return
			end

			local layout = result:match("([^\r\n]+)")
			indicator:set({ drawing = layout ~= nil and layout:match("accordion") ~= nil })
		end)
	end

	indicator:subscribe({ "aerospace_workspace_change", "aerospace_layout_change" }, update)
	update()
end

return add_layout_indicator
