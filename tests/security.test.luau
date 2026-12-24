-- A safe opens the security tier and the store work under it.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local SAFE = 61

local function world()
	T.fake("PLAYER::PLAYER_PED_ID", "h", PLAYER)
	T.fake("PLAYER::_GET_PARTNER_PED", "h", PARTNER)
	T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
	T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 10.0, 20.0, 30.0)
	T.fake("PED::IS_PED_SHOOTING", "b", false)
	T.fake("PED::IS_PED_IN_MELEE_COMBAT", "b", false)
	T.fake("PED::IS_PED_IN_COMBAT", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "b", true)
	T.fake("PED::IS_ANY_HOSTILE_PED_NEAR_POINT", "b", false)
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", false)
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	-- Cash, tills, cases, jewelry, and drugs are the 47 rows before the first safe.
	local seq = {}
	for _ = 1, 47 do
		table.insert(seq, 0)
	end
	table.insert(seq, SAFE)
	T.fake_seq("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", seq)
end

T.test("starting a safe opens cameras, alarms, safes, and the store", function()
	world()
	T.wait(200)
	T.logged("Robbery Partner: player started safe")
	T.logged("Robbery Partner: opened security")
	T.logged("Robbery Partner: opened loot")
	T.equal(T.log_count("Robbery Partner: opened cctv"), 0)
	T.equal(T.log_count("Robbery Partner: opened alarm"), 0)
	T.equal(T.log_count("Robbery Partner: opened safe"), 0)
end)
