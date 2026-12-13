local accent = 0xffd5beff
local width, inset = 284, 16

local function heading(parent, glyph, title)
  sbar.add("item", parent.name .. ".heading", {
    position = "popup." .. parent.name,
    width = width,
    icon = { string = glyph, color = accent, padding_left = inset, padding_right = 9,
      font = "0xProto Nerd Font:Regular:16.0" },
    label = { string = title, font = "SF Pro Rounded:Semibold:15.0" },
    background = { drawing = true, height = 1, y_offset = -16, color = 0x19ffffff },
  })
end

local function row(parent, key, title)
  local item = sbar.add("item", parent.name .. "." .. key, {
    position = "popup." .. parent.name,
    icon = { string = title, width = 90, padding_left = inset, color = 0xffaaa9bd,
      font = "SF Pro Text:Regular:13.0" },
    label = { string = "—", width = width - 90, align = "right", padding_right = inset,
      font = "SF Pro Text:Medium:13.0", max_chars = 23 },
  })
  return function(value) item:set({ label = { string = value or "—" } }) end
end

local function clock(item)
  local date = row(item, "date", "Date")
  local time = row(item, "time", "Local time")
  local function update()
    item:set({ label = os.date("%H:%M") })
    date(os.date("%a, %d %b %Y"))
    time(os.date("%H:%M %Z"))
  end
  item:set({ update_freq = 5 })
  item:subscribe({ "routine", "system_woke" }, update)
  update()
  return update
end

local function battery(item)
  local charge = row(item, "charge", "Charge")
  local state = row(item, "state", "Status")
  local remaining = row(item, "remaining", "Remaining")
  local function update()
    sbar.exec("pmset -g batt", function(info)
      local percent, status = info:match("(%d+)%%;%s*([^;]+)")
      local level = tonumber(percent) or 0
      local icons = { "", "", "", "", "" }
      item:set({ icon = status == "charging" and "󰂄" or icons[math.ceil(level / 20)] or icons[1] })
      charge(percent and percent .. "%")
      state(status)
      remaining(info:match("(%d+:%d+) remaining") or "No estimate")
    end)
  end
  item:set({ update_freq = 120 })
  item:subscribe({ "routine", "power_source_change", "system_woke" }, update)
  update()
  return update
end

local function volume(item)
  local output = sbar.add("item", "orbit.volume.output", {
    position = "popup." .. item.name, width = width,
    icon = { string = "", padding_left = inset, padding_right = 9, color = accent,
      font = "0xProto Nerd Font:Regular:16.0" },
    label = { string = "Audio output", font = "SF Pro Rounded:Semibold:15.0", max_chars = 27 },
  })
  local level = row(item, "level", "Volume")
  local slider = sbar.add("slider", width - 2 * inset, {
    position = "popup." .. item.name, padding_left = inset, padding_right = inset,
    icon = { drawing = false }, label = { drawing = false },
    slider = {
      highlight_color = accent,
      background = { height = 6, corner_radius = 3, color = 0xff404052 },
      knob = { string = "●", font = "SF Pro:Regular:14.0", color = 0xffffffff, drawing = true },
    },
    click_script = 'osascript -e "set volume output volume $PERCENTAGE"',
  })
  item:subscribe("volume_change", function(env)
    local n = tonumber(env.INFO)
    if not n then return end
    item:set({ icon = n == 0 and "󰖁" or n < 35 and "" or "" })
    level(n .. "%")
    slider:set({ slider = { percentage = n } })
  end)
  item:subscribe("mouse.scrolled", function(env)
    local delta = tonumber(env.INFO.delta) * (env.INFO.modifier == "ctrl" and 1 or 5)
    sbar.exec(([[osascript -e 'set volume output volume ((output volume of (get volume settings)) + (%g))']]):format(delta))
  end)
  return function()
    sbar.exec("SwitchAudioSource -t output -c 2>/dev/null", function(name)
      output:set({ label = { string = name:match("[^\r\n]+") or "Audio output" } })
    end)
  end
end

local function wifi(item)
  local network = row(item, "network", "Network")
  local address = row(item, "ip", "Local IP")
  sbar.add("item", "orbit.wifi.settings", {
    position = "popup." .. item.name,
    icon = { drawing = false },
    width = width,
    label = { string = "Wi-Fi Settings  ↗", padding_left = inset, color = accent,
      font = "SF Pro Text:Medium:13.0" },
    click_script = "open 'x-apple.systempreferences:com.apple.wifi-settings-extension'",
  })
  local function update()
    sbar.exec([=[
      dev=$(networksetup -listallhardwareports | awk '/Hardware Port: Wi-Fi/{getline; print $2; exit}')
      ip=$(ipconfig getifaddr "$dev" 2>/dev/null)
      ssid=$(networksetup -getairportnetwork "$dev" 2>/dev/null | sed -n 's/^Current Wi-Fi Network: //p')
      if [ -z "$ssid" ]; then
        ssid=$(ipconfig getsummary "$dev" 2>/dev/null | sed -n 's/^[[:space:]]*SSID : //p')
      fi
      printf '%s\n%s' "$ip" "$ssid"
    ]=], function(result)
      local ip, ssid = result:match("^([^\n]*)\n([^\n]*)")
      local connected = ip and ip ~= ""
      item:set({ icon = connected and "󰖩" or "󰖪" })
      address(connected and ip or nil)
      if not ssid or ssid == "" or ssid:lower():find("redacted") then
        ssid = connected and "Hidden by macOS" or "Unavailable"
      end
      network(ssid)
    end)
  end
  item:subscribe({ "wifi_change", "system_woke" }, update)
  update()
  return update
end

local normal = accent
local function graph_color(color)
  return { color = color, fill_color = (color & 0xffffff) | 0x40000000 }
end

local function metrics(item)
  local loads, critical, color = {}, false, normal
  local function update_color()
    local next_color = critical and 0xffff647c or normal
    local now = os.time()
    for _, load in pairs(loads) do
      if now - load.updated <= 6 then
        if now - load.since >= 20 then next_color = 0xffff647c end
        if next_color == normal then next_color = 0xffffca69 end
      end
    end
    if color ~= next_color then
      color = next_color
      item:set({ graph = graph_color(color) })
    end
  end

  -- vm.memory_pressure from the RAM helper isn't the macOS pressure level.
  local function pressure()
    sbar.exec("sysctl -n kern.memorystatus_vm_pressure_level", function(result)
      critical = tonumber(result) == 4
      update_color()
    end)
  end
  item:set({ update_freq = 10 })
  item:subscribe({ "routine", "system_woke" }, pressure)
  pressure()
  for _, spec in ipairs({ { "cpu", "total_load" }, { "gpu", "load" }, { "ram", "used_percent" } }) do
    local key, field = spec[1], spec[2]
    local value = row(item, key, key:upper())
    local event = key .. "_update"
    sbar.add("event", event)
    item:subscribe(event, function(env)
      local n = tonumber(env[field])
      if not n or n < 0 or n > 100 then return value(nil) end
      value(n .. "%")
      if key == "ram" then return end
      if key == "cpu" then item:push({ n / 100 }) end
      local now, previous = os.time(), loads[key]
      if n >= 80 then
        local continuous = previous and now - previous.updated <= 6
        loads[key] = { since = continuous and previous.since or now, updated = now }
      else
        loads[key] = nil
      end
      update_color()
    end)
    -- Reuse running providers across config reloads.
    local bin = key .. "_load"
    sbar.exec(('pgrep -x %s >/dev/null || exec "$CONFIG_DIR/helpers/event_providers/%s/bin/%s" %s 2.0')
      :format(bin, bin, bin, event))
  end
end

return function(position)
  local notch = position == "center_right"
  local edge = notch and 16 or 13
  local specs = {
    { "clock", clock, false, 7, edge },
    { "battery", battery, "", 7, 7 },
    { "volume", volume, "", 7, 7 },
    { "wifi", wifi, "󰖩", 7, 7 },
    { "metrics", metrics, false, edge, 7 },
  }
  local active
  local function close()
    if active then active:set({ popup = { drawing = false } }) end
    active = nil
  end
  for i = 1, #specs do
    -- Right grows leftward; SketchyBar's 'e' grows rightward from the notch.
    local key, setup, glyph, left, right = table.unpack(specs[notch and #specs + 1 - i or i])
    local text = { padding_left = left, padding_right = right }
    -- Mono squeezes the wide status glyphs into a single character cell.
    if glyph then
      text.font = { family = "0xProto Nerd Font", style = "Regular", size = key == "battery" and 16 or 19 }
    end
    local props = {
      position = notch and "e" or position,
      popup = { align = notch and "center" or "right", height = 32 },
    }
    local item
    if key == "clock" then text.font = "SF Pro Rounded:Semibold:15.0" end
    if key == "metrics" then
      props.padding_left, props.padding_right = left, right
      props.icon, props.label = { drawing = false }, { drawing = false }
      props.graph = graph_color(normal)
      props.graph.line_width = 1.4
      props.background = { drawing = true, color = 0x00000000, height = 21 }
      item = sbar.add("graph", "orbit.metrics", 44, props)
    else
      text.string = glyph or os.date("%H:%M")
      props.icon = glyph and text or { drawing = false }
      props.label = glyph and { drawing = false } or text
      item = sbar.add("item", "orbit." .. key, props)
    end
    if key == "clock" then heading(item, "", "Date & Time") end
    if key == "battery" then heading(item, "", "Battery") end
    if key == "wifi" then heading(item, "󰖩", "Wi-Fi") end
    if key == "metrics" then heading(item, "", "Performance") end
    local refresh = setup(item)
    item:subscribe({ "mouse.entered", "mouse.exited" }, function(env)
      local hover = env.SENDER == "mouse.entered"
      sbar.animate("tanh", 8, function()
        item:set({ y_offset = hover and 2 or 0 })
      end)
    end)
    item:subscribe("mouse.clicked", function()
      local opening = active ~= item
      close()
      if not opening then return end
      active = item
      if refresh then refresh() end
      item:set({ popup = { drawing = true, y_offset = -5 } })
      sbar.animate("tanh", 11, function()
        item:set({ popup = { y_offset = 5 } })
      end)
    end)
    item:subscribe("mouse.exited.global", close)
  end
  return { "orbit.clock", "orbit.battery", "orbit.volume", "orbit.wifi", "orbit.metrics" }
end
