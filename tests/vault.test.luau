-- Vault help stays off unless vault-sticky-bombs is loaded.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local DOOR = 51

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
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", true)
	T.fake("WEAPON::GET_PED_AMMO_BY_TYPE", "i32", 2)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", DOOR)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	T.fake("MISC::GET_PROJECTILE_OF_PROJECTILE_TYPE_WITHIN_DISTANCE", "b", true)
end

T.test("vault door alone does not plant a sticky", function()
	world()
	T.wait(400)
	T.assert_not_called("MISC::SHOOT_SINGLE_BULLET_BETWEEN_COORDS")
	T.equal(T.log_count("Robbery Partner: vault-sticky-bombs detected"), 0)
end)

T.test("vault open event enables the vault mod flag", function()
	world()
	vise.events.emit("vaultbreach.opened", { door = DOOR })
	T.wait(200)
	T.logged("Robbery Partner: vault door opened")
end)
