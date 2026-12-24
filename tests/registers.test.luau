-- After the player starts a register, the partner opens a different register.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local TILL = 44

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
	T.fake("TASK::_IS_WORLD_ITEM_INTERACTED_BY_PED", "b", true)
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	T.fake("TASK::GET_IS_CARRIABLE_ENTITY", "b", false)
	-- 15 cash rows come before prop_am_till_01a.
	local seq = {}
	for _ = 1, 15 do
		table.insert(seq, 0)
	end
	table.insert(seq, TILL)
	T.fake_seq("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", seq)
end

T.test("a started register sends the partner to open a register", function()
	world()
	T.wait(150)
	T.logged("Robbery Partner: player started till")
	T.logged("Robbery Partner: opened loot")
	T.equal(T.log_count("Robbery Partner: opened security"), 0)
	-- The player is still on a till, so the partner leaves that one alone.
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", 45)
	T.wait(200)
	T.equal(T.log_count("Robbery Partner: partner opening a different register"), 0)
	-- Once the player is off the register, the partner opens the other one.
	T.fake("TASK::_IS_WORLD_ITEM_INTERACTED_BY_PED", "b", false)
	T.wait(300)
	T.logged("Robbery Partner: partner opening a different register")
	local calls = T.calls("TASK::_STUFF_ROBBERY_ITEM_FOR_PED", "h,i32,u32,i32,i32,h,h,u32,f32,b")
	T.truthy(#calls >= 1)
	T.equal(calls[1][1], PARTNER)
	T.equal(calls[#calls][6], 45)
end)
