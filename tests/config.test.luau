-- Saved settings change what the partner is allowed to do.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local CASH = 31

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
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", CASH)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	T.fake("TASK::GET_IS_CARRIABLE_ENTITY", "b", false)
end

T.test("turning loose cash off leaves the bundle alone", function()
	T.storage_seed("robbery_partner", {
		loose_cash = false,
		loose_drugs = false,
		loose_bags = false,
	})
	T.reload("robbery_partner.luau")
	world()
	T.wait(500)
	T.assert_not_called("TASK::_STUFF_ROBBERY_ITEM_FOR_PED")
end)

T.test("a saved pause stays paused after reload", function()
	T.storage_seed("robbery_partner", {
		enabled = false,
		loose_cash = true,
	})
	T.reload("robbery_partner.luau")
	world()
	T.wait(400)
	T.assert_not_called("TASK::_STUFF_ROBBERY_ITEM_FOR_PED")
	T.press("F8")
	T.wait(200)
	T.logged("Robbery Partner: resumed")
	world()
	T.wait(400)
	T.assert_called("TASK::_STUFF_ROBBERY_ITEM_FOR_PED")
end)
