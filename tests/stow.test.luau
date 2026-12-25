-- After the player puts a bag in the car, the partner stows their own bag.
local T = require("vise_test")

local PLAYER = 11
local PARTNER = 22
local BAG = 71
local VEHICLE = 91

local function world()
	T.fake("PLAYER::PLAYER_PED_ID", "h", PLAYER)
	T.fake("PLAYER::_GET_PARTNER_PED", "h", PARTNER)
	T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
	T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 10.0, 20.0, 30.0)
	T.fake("ENTITY::IS_ENTITY_A_VEHICLE", "b", true)
	T.fake("PED::IS_PED_SHOOTING", "b", false)
	T.fake("PED::IS_PED_IN_MELEE_COMBAT", "b", false)
	T.fake("PED::IS_PED_IN_COMBAT", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED", "b", false)
	T.fake("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "b", false)
	T.fake("PED::IS_ANY_HOSTILE_PED_NEAR_POINT", "b", false)
	T.fake("ENTITY::_IS_ENTITY_FULLY_LOOTED", "b", false)
	T.fake("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_PED", "b", false)
	T.fake("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_VEHICLE", "b", false)
	T.fake("TASK::GET_IS_CARRIABLE_ENTITY", "b", false)
	T.fake("WEAPON::GET_SELECTED_PED_WEAPON", "u32", 0xA2719263)
	T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", false)
	T.fake("WEAPON::GET_WEAPONTYPE_GROUP", "i32", 0)
	T.fake("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "u32", 0)
	T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", false)
	T.fake("PED::GET_VEHICLE_PED_IS_USING", "h", 0)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", BAG)
	T.fake("PLAYER::GET_PLAYERS_LAST_VEHICLE", "h", VEHICLE)
	T.fake("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN", "b", true)
	T.fake("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "f32", 1.0)
	T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", 0)
	T.fake("ENTITY::GET_ENTITY_MODEL", "u64", 0)
	T.fake("TASK::_TASK_VEHICLE_STORAGE_INTERACTION", "b", true)
end

local function handle_id(bytes: { number }, offset: number): number
	return bytes[offset + 1] + bytes[offset + 2] * 256 + bytes[offset + 3] * 65536 + bytes[offset + 4] * 16777216
end

T.test("an open boot is noticed when the player bag leaves beside the car", function()
	world()
	T.wait(300)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.wait(300)
	T.logged("Robbery Partner: player stowed a bag by the open boot")
	T.assert_called("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN")
	T.assert_not_called("TASK::_STUFF_ROBBERY_ITEM_FOR_PED")
end)

T.test("the partner stows a carried bag into the last vehicle", function()
	world()
	T.wait(300)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.wait(300)
	T.logged("Robbery Partner: player stowed a bag by the open boot")
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", BAG)
	T.wait(300)
	local calls = T.calls("TASK::_TASK_VEHICLE_STORAGE_INTERACTION", "h,buf:64")
	T.truthy(#calls >= 1)
	T.equal(calls[1][1], PARTNER)
	local params = calls[1][2]
	T.equal(params[5], 3)
	T.equal(params[0x34 + 1], 2)
	T.equal(handle_id(params, 0x10), VEHICLE)
	T.logged("Robbery Partner: partner started stowing a bag in the vehicle")
	T.assert_not_called("TASK::_STUFF_ROBBERY_ITEM_FOR_PED")
end)

T.test("the partner walks to the vehicle before stowing a bag", function()
	world()
	T.wait(80)
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", 0)
	T.wait(80)
	T.logged("Robbery Partner: player stowed a bag by the open boot")
	T.fake("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h", BAG)
	local near = { x = 10.0, y = 20.0, z = 30.0 }
	local far = { x = 10.0, y = 20.0, z = 40.0 }
	-- The stow tick reads the partner, then the vehicle, as its fourth and fifth coords.
	T.fake_seq("ENTITY::GET_ENTITY_COORDS", "v3", { near, near, near, near, far, near })
	vise.wait(0)
	T.assert_called("TASK::TASK_GO_TO_ENTITY")
	local calls = T.calls("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32")
	T.equal(calls[1][1], PARTNER)
	T.equal(calls[1][2], VEHICLE)
end)
