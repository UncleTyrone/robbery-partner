-- A van with drugs in reach is a drug job for the partner.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local VAN = 55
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
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.fake("VEHICLE::GET_CLOSEST_VEHICLE", "h", VAN)
	T.fake("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN", "b", true)
	T.fake("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "f32", 1.0)
	T.fake("VEHICLE::IS_VEHICLE_DOOR_DAMAGED", "b", false)
	T.fake("VEHICLE::_DOES_VEHICLE_HAVE_DOOR", "b", true)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	T.fake("TASK::GET_IS_CARRIABLE_ENTITY", "b", false)
	T.fake("TASK::_TASK_VEHICLE_DOOR_INTERACT", "b", true)
	-- 33 rows come before the first bagged drug.
	local seq = {}
	for _ = 1, 33 do
		table.insert(seq, 0)
	end
	table.insert(seq, DRUG)
	T.fake_seq("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", seq)
end

T.test("an opened van rear lets the partner take the drugs", function()
	world()
	T.wait(200)
	T.logged("Robbery Partner: player started van")
	T.logged("Robbery Partner: van rear is open")
	local calls = T.calls("TASK::_STUFF_ROBBERY_ITEM_FOR_PED", "h,i32,u32,i32,i32,h,h,u32,f32,b")
	T.truthy(#calls >= 1)
	T.equal(calls[1][1], PARTNER)
	T.equal(calls[1][6], DRUG)
end)

T.test("a closed van rear is opened while the van and its drugs are in reach", function()
	world()
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", true)
	T.wait(200)
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", false)
	T.fake("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN", "b", false)
	T.fake("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "f32", 0.0)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", DRUG)
	T.wait(300)
	T.assert_called("TASK::_TASK_VEHICLE_DOOR_INTERACT")
	local calls = T.calls("TASK::_TASK_VEHICLE_DOOR_INTERACT", "h,buf:64,i32,b")
	T.equal(calls[1][1], PARTNER)
	T.equal(calls[1][3], 2)
	T.equal(calls[1][4], false)
	local params = calls[1][2]
	local vehicle = params[0x10 + 1] + params[0x10 + 2] * 256 + params[0x10 + 3] * 65536 + params[0x10 + 4] * 16777216
	T.equal(vehicle, VAN)
	T.logged("Robbery Partner: partner opened van door")
end)
