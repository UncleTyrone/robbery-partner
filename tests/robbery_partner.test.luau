-- Offline checks for Robbery Partner.
-- Natives answer with zeros unless a test fakes them.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local CASH_A = 31
local CASH_B = 32
local PISTOL = 0x7F0243FE
local function world()
	T.fake("PLAYER::PLAYER_PED_ID", "h", PLAYER)
	T.fake("PLAYER::_GET_PARTNER_PED", "h", PARTNER)
	T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
	T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 10.0, 20.0, 30.0)
	T.fake("PED::IS_PED_SHOOTING", "b", false)
	T.fake("PED::IS_PED_IN_MELEE_COMBAT", "b", false)
	T.fake("PED::IS_PED_IN_COMBAT", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "b", false)
	T.fake("PED::IS_ANY_HOSTILE_PED_NEAR_POINT", "b", false)
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", false)
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", CASH_A)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
end

T.test("starts ticking", function()
	T.wait(100)
	T.logged("Robbery Partner: tick active")
end)

T.test("loose cash in reach is taken", function()
	world()
	T.wait(400)
	T.assert_called("TASK::_STUFF_ROBBERY_ITEM_FOR_PED")
	T.assert_not_called("WEAPON::SET_CURRENT_PED_WEAPON")
	T.logged("Robbery Partner: discovery prop_am_com_cash_pile_used_02a")
end)

T.test("player cash start sends the partner to a different bundle", function()
	world()
	T.wait(200)
	-- The tracked bundle is gone, and a second bundle is what the next closest query returns.
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", 0)
	T.wait(200)
	T.logged("Robbery Partner: player started cash")
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", true)
	T.wait(200)
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", false)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", CASH_B)
	T.wait(300)
	local calls = T.calls("TASK::_STUFF_ROBBERY_ITEM_FOR_PED", "h,i32,u32,i32,i32,h,h,u32,f32,b")
	T.truthy(#calls >= 1)
	T.equal(calls[#calls][1], PARTNER)
	T.equal(calls[#calls][6], CASH_B)
end)

T.test("threat cancels loot and weapon swap", function()
	world()
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", PISTOL)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", true)
	T.fake("PED::IS_PED_SHOOTING", "b", true)
	T.wait(300)
	T.assert_called("TASK::_CLEAR_SPECIFIC_PED_TASK")
	T.assert_not_called("WEAPON::SET_CURRENT_PED_WEAPON")
	local clears = T.calls("TASK::_CLEAR_SPECIFIC_PED_TASK", "h")
	T.equal(clears[1][1], PARTNER)
end)
