-- Loose cash, drugs, and carry bags.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local DRUG = 41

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
	T.fake("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_PED", "b", false)
	T.fake("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_VEHICLE", "b", false)
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", DRUG)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	T.fake("TASK::GET_IS_CARRIABLE_ENTITY", "b", false)
end

T.test("loose drugs are taken without the player starting them", function()
	world()
	T.wait(400)
	T.logged("Robbery Partner: activated prop_am_com_cash_pile_used_01a")
	local calls = T.calls("TASK::_STUFF_ROBBERY_ITEM_FOR_PED", "h,i32,u32,i32,i32,h,h,u32,f32,b")
	T.truthy(#calls >= 1)
	T.equal(calls[1][1], PARTNER)
	T.equal(calls[1][6], DRUG)
end)
