-- Help pauses in a vehicle. After exit, a far trunk is a walk, and the HUD leaves "in a vehicle".
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local VEHICLE = 91
local PISTOL = 0x7F0243FE
local UNARMED = 0xA2719263
local UNARMED_HANDS = 0x5595784F
local NEAR = { x = 10.0, y = 20.0, z = 30.0 }
-- 10 m from the partner: outside the 4.5 m trunk range and inside the 18 m search range.
local FAR = { x = 10.0, y = 20.0, z = 40.0 }

local function world()
	T.fake("PLAYER::PLAYER_PED_ID", "h", PLAYER)
	T.fake("PLAYER::_GET_PARTNER_PED", "h", PARTNER)
	T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
	T.fake("ENTITY::GET_ENTITY_COORDS", "v3", NEAR.x, NEAR.y, NEAR.z)
	T.fake("ENTITY::IS_ENTITY_A_VEHICLE", "b", true)
	T.fake("PED::IS_PED_SHOOTING", "b", false)
	T.fake("PED::IS_PED_IN_MELEE_COMBAT", "b", false)
	T.fake("PED::IS_PED_IN_COMBAT", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "b", false)
	T.fake("PED::IS_ANY_HOSTILE_PED_NEAR_POINT", "b", false)
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", true)
	T.fake("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_PED", "b", false)
	T.fake("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_VEHICLE", "b", false)
	T.fake("TASK::GET_IS_CARRIABLE_ENTITY", "b", false)
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", UNARMED)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("PLAYER::GET_PLAYERS_LAST_VEHICLE", "h", VEHICLE)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", 0)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
end

T.test("help pauses while the player is in a vehicle and resumes after exit", function()
	T.reset()
	T.reload("robbery_partner.luau")
	world()
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", VEHICLE)
	T.wait(200)
	T.logged("Robbery Partner: idle: in a vehicle")
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.wait(200)
	T.logged("Robbery Partner: idle: watching")
	T.equal(T.log_count("Robbery Partner: tick error"), 0)
end)

T.test("after leaving a vehicle the partner walks to a trunk that is out of reach", function()
	T.reset()
	T.reload("robbery_partner.luau")
	world()
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", VEHICLE)
	T.wait(80)
	T.logged("Robbery Partner: idle: in a vehicle")
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	-- One tick reads threat, discover, partner, then the vehicle. The vehicle is the fifth read.
	T.fake_seq("ENTITY::GET_ENTITY_COORDS", "v3", { NEAR, NEAR, NEAR, NEAR, FAR, NEAR })
	T.fake_seq("WEAPON::GET_SELECTED_PED_WEAPON", "u32", { PISTOL, UNARMED, PISTOL, UNARMED })
	vise.wait(0)
	T.assert_called("TASK::TASK_GO_TO_ENTITY")
	local calls = T.calls("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32")
	T.truthy(#calls >= 1)
	T.equal(calls[1][1], PARTNER)
	T.equal(calls[1][2], VEHICLE)
	T.equal(T.log_count("Robbery Partner: tick error"), 0)
	T.logged("Robbery Partner: helping: walking to the trunk")
end)

T.test("empty hands reported as the live unarmed hash do not send the partner to the trunk", function()
	T.reset()
	T.reload("robbery_partner.luau")
	world()
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", true)
	T.fake_out_buf("WEAPON::GET_CURRENT_PED_WEAPON", 2, "u32", UNARMED_HANDS)
	T.wait(200)
	T.assert_not_called("TASK::TASK_GO_TO_ENTITY")
	T.assert_not_called("TASK::_TASK_VEHICLE_TRANSFER_INVENTORY_ITEM")
	T.equal(T.log_count("Robbery Partner: wheel differs"), 0)
	T.logged("Robbery Partner: idle: watching")
end)
