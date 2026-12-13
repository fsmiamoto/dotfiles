local icons = {
	Slack = '', Mail = '', Term = '', Notes = '󰠮', Jira = '', GitHub = '',
	ChatGPT = '', Grok = '󰚩', Cal = '', Anki = '', WhatsApp = '',
}

local function pill(name, members, island)
	sbar.add('bracket', 'orbit.' .. name, members, {
		background = {
			drawing = true, color = island and 0xff000000 or 0xe5211e36,
			height = island and 38 or 32, corner_radius = island and 18 or 16,
			border_width = island and 0 or 1, border_color = 0x28ffffff,
		},
	})
end

local function workspaces(island, controls)
	sbar.exec('aerospace list-workspaces --all', function(output)
		local names, items, members = {}, {}, {}
		for name in output:gmatch('[^\r\n]+') do table.insert(names, name) end
		-- A zero-width item paints behind the icons without moving their hit boxes.
		local position = island and 'q' or 'left'
		local side = island and 'padding_right' or 'padding_left'
		local size, gap = 28, 3
		local marker = sbar.add('item', 'orbit.glide', {
			position = position, width = 0, drawing = false,
			icon = { width = size, background = {
				drawing = true, color = 0xffe2d5ff, height = size, corner_radius = 8,
			} },
			label = { drawing = false },
		})
		local order = {}
		-- q grows leftward from the notch. Preserve the same reading order in both layouts.
		for i = 1, #names do
			local name = names[island and (#names - i + 1) or i]
			local item = sbar.add('item', 'orbit.space.' .. name, {
				position = position, drawing = false,
				padding_left = gap, padding_right = gap,
				icon = {
					string = icons[name] or (tonumber(name) and name or utf8.char(utf8.codepoint(name))),
					font = not icons[name] and 'SF Pro Rounded:Semibold:15.0' or nil,
					align = 'center', width = size,
				},
				label = { drawing = false },
			})
			table.insert(order, name)
			item:subscribe('mouse.clicked', function()
				sbar.exec("aerospace workspace '" .. name:gsub("'", "'\\''") .. "'")
			end)
			items[name] = item
			table.insert(members, item.name)
		end
		if island then
			for _, member in ipairs(controls) do table.insert(members, member) end
		end
		if #members > 0 then pill('map', members, island) end

		local generation, occupied, last, active, offset = 0, {}, {}
		local function render(focused)
			local visible = {}
			local cursor, destination = gap, nil
			for _, name in ipairs(order) do
				visible[name] = name == focused or occupied[name]
				if visible[name] then
					if name == focused then destination = cursor end
					cursor = cursor + size + 2 * gap
				end
				if visible[name] ~= last[name] then
					items[name]:set({ drawing = visible[name] or false })
				end
			end
			last = visible
			if active == focused and offset == destination then return end
			local function move()
				marker:set({ [side] = destination })
				if active and active ~= focused then items[active]:set({ icon = { color = 0xfff6f4ff } }) end
				items[focused]:set({ icon = { color = 0xff302248 } })
			end
			if offset and offset ~= destination then
				sbar.animate('sin', 11, move)
			else
				move()
				marker:set({ drawing = true })
			end
			active, offset = focused, destination
		end

		local function refresh(env)
			-- Start the glide on the AeroSpace event, before querying occupancy.
			local target = env and env.FOCUSED_WORKSPACE
			if target and items[target] then render(target) end
			generation = generation + 1
			local request = generation
			sbar.exec('aerospace list-workspaces --focused && aerospace list-workspaces --monitor all --empty no', function(result)
				if request ~= generation then return end
				local lines = result:gmatch('[^\r\n]+')
				local focused = lines()
				if not items[focused] then return end
				occupied = {}
				for name in lines do occupied[name] = true end
				render(focused)
			end)
		end
		-- Periodic fallback catches windows moved without a focus change.
		local watcher = sbar.add('item', 'orbit.watcher', { drawing = false, updates = true, update_freq = 15 })
		watcher:subscribe({ 'aerospace_workspace_change', 'front_app_switched', 'routine', 'system_woke' }, refresh)
		refresh()
	end)
end

return function(variant)
	local island = variant == 'd'
	sbar.bar({ color = 0x00000000, height = 38, notch_width = 210, padding_left = 10, padding_right = 10 })
	sbar.default({
		padding_left = 0, padding_right = 0,
		icon = { font = '0xProto Nerd Font Mono:Regular:17.0', color = 0xfff6f4ff },
		label = { font = 'SF Pro:Semibold:15.0', color = 0xfff6f4ff },
		background = { drawing = false },
		popup = { height = 30, blur_radius = 34, background = {
			drawing = true, color = 0xeb15151f, border_color = 0x24ffffff, border_width = 1, corner_radius = 13,
			shadow = { drawing = true },
		} },
	})
	local controls = require('orbit_widgets')(island and 'center_right' or 'right')
	if not island then
		pill('controls', controls, false)
	end
	workspaces(island, controls)
end
