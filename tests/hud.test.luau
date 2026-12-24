-- HUD setup runs on the first tick. Overlay drawing itself needs the live overlay.
local T = require("vise_test")

T.test("first tick reports overlay and HUD setup", function()
	T.wait(200)
	T.logged("Robbery Partner: tick active")
	T.logged("Robbery Partner: overlay is off")
end)

T.test("settings menu is published for the VISE extensions page", function()
	T.wait(200)
	T.logged("Robbery Partner: settings menu registered")
end)
