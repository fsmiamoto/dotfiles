-- Require the sketchybar module
sbar = require("sketchybar")

-- Set the bar name, if you are using another bar instance than sketchybar
-- sbar.set_bar_name("bottom_bar")

-- Bundle the entire initial configuration into a single message to sketchybar
sbar.begin_config()
local selection = io.open(os.getenv("HOME") .. "/.cache/sketchybar-orbit")
local variant = selection and selection:read("l")
if selection then selection:close() end

if variant == "c" or variant == "d" then
	require("orbit")(variant)
else
	require("bar")
	require("default")
	require("items")
end
sbar.end_config()

-- Run the event loop of the sketchybar module (without this there will be no
-- callback functions executed in the lua module)
sbar.event_loop()
