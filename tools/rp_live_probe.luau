--!strict
-- Live probe. Compares the inventory guid with the attach-point guid, then
-- calls the trunk transfer with each guid the game accepts.

local SLOT_ANY = 0xA1212100
local HASHES = { 0xD20C3144, 0x362C337E, 0xE685E32F, 0x3B209582 }

local function native(name: string, signature: string, ...: any): (boolean, ...any)
	return pcall(vise.native.call, name, signature, ...)
end

local function exists(handle: any): boolean
	if not vise.native.handle_valid(handle) then
		return false
	end
	local ok, present = native("ENTITY::DOES_ENTITY_EXIST", "h->b", handle)
	return ok and present == true
end

local function guid_nonzero(guid: buffer): boolean
	for index = 0, 15 do
		if buffer.readu8(guid, index) ~= 0 then
			return true
		end
	end
	return false
end

local function guid_hex(guid: buffer): string
	local bits = {}
	for index = 0, 15 do
		table.insert(bits, string.format("%02X", buffer.readu8(guid, index)))
	end
	return table.concat(bits)
end

local function guid_same(a: buffer, b: buffer): boolean
	for index = 0, 15 do
		if buffer.readu8(a, index) ~= buffer.readu8(b, index) then
			return false
		end
	end
	return true
end

local function say(line: string)
	if #line > 240 then
		line = string.sub(line, 1, 240)
	end
	vise.log(line)
end

local function inventory_id(native_name: string, handle: any): number?
	local ok, inv = native(native_name, "h->i32", handle)
	if not (ok and type(inv) == "number") then
		return nil
	end
	local ok_valid, valid = native("INVENTORY::_INVENTORY_GET_INVENTORY_IS_VALID", "i32->b", inv)
	if ok_valid and valid == true then
		return inv
	end
	return nil
end

local function item_read(inv: number, guid: buffer): (boolean, number, number, number)
	local item = buffer.create(0x40)
	local ok, found = native("INVENTORY::INVENTORY_GET_INVENTORY_ITEM", "i32,buf,buf,b->b", inv, guid, item, false)
	if ok and found == true then
		return true, buffer.readu32(item, 0x10), buffer.readu32(item, 0x24), buffer.readu8(item, 0x28)
	end
	return false, 0, 0, 0
end

local function find_guid(inv: number, hash: number): buffer?
	for root = 0, 12 do
		local parent = buffer.create(16)
		local ok_root, found_root = native("INVENTORY::_INVENTORY_FIND_GUID_AT_SLOT", "i32,i32,buf->b", inv, root, parent)
		if ok_root and found_root == true and guid_nonzero(parent) then
			local out = buffer.create(16)
			local ok_guid, found_guid = native(
				"INVENTORY::INVENTORY_GET_GUID_FROM_ITEMID",
				"i32,buf,u32,u32,buf->b",
				inv,
				parent,
				hash,
				SLOT_ANY,
				out
			)
			if ok_guid and found_guid == true and guid_nonzero(out) then
				local hit, found_hash = item_read(inv, out)
				if hit and found_hash == hash then
					return out
				end
			end
		end
	end
	return nil
end

local function weapon_item_equipped(inv: number, guid: buffer): string
	local ok, equipped = native("INVENTORY::_INVENTORY_IS_WEAPON_ITEM_EQUIPPED", "i32,buf->b", inv, guid)
	if not ok then
		return "err"
	end
	return tostring(equipped == true)
end

local function weapon_valid(hash: number): string
	local ok, valid = native("WEAPON::IS_WEAPON_VALID", "u32->b", hash)
	if not ok then
		return "err"
	end
	return tostring(valid == true)
end

local function entity_type(handle: any): number
	local ok, kind = native("ENTITY::GET_ENTITY_TYPE", "h->u32", handle)
	if ok and type(kind) == "number" then
		return kind
	end
	return -1
end

local function attach_guid(ped: any, inv: number, hash: number): buffer?
	for attach = 0, 17 do
		local guid = buffer.create(16)
		local ok, found = native("WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT", "h,buf,i32,b->b", ped, guid, attach, false)
		if ok and found == true and guid_nonzero(guid) then
			local hit, found_hash = item_read(inv, guid)
			if hit and found_hash == hash then
				return guid
			end
		end
	end
	return nil
end

local function dist_to(ped: any, entity: any): number
	local ok_p, px, py, pz = native("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
	local ok_e, ex, ey, ez = native("ENTITY::GET_ENTITY_COORDS", "h,b->v3", entity, true)
	if not (ok_p and ok_e and type(px) == "number" and type(ex) == "number") then
		return -1
	end
	local dx, dy, dz = px - ex, py - ey, pz - ez
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function using_vehicle(ped: any): any
	local ok, vehicle = native("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
	if ok and exists(vehicle) then
		return vehicle
	end
	return nil
end

local function last_vehicle(): any
	local ok, vehicle = native("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
	if ok and exists(vehicle) then
		return vehicle
	end
	return nil
end

local function boot_ratio(vehicle: any): number
	local ok, ratio = native("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", vehicle, 5)
	if ok and type(ratio) == "number" then
		return ratio
	end
	return -1
end

local function transfer(ped: any, vehicle: any, inv: number, guid: buffer): (boolean, boolean, boolean)
	local params = buffer.create(0x60)
	buffer.writei32(params, 0x04, 2)
	buffer.writestring(params, 0x10, vehicle, 16)
	buffer.writei32(params, 0x34, 2)
	local out = buffer.create(16)
	local ok, started = native("TASK::_TASK_VEHICLE_TRANSFER_INVENTORY_ITEM", "h,buf,i32,buf,buf->b", ped, params, inv, guid, out)
	return ok, started == true, guid_nonzero(out)
end

local phase = 0
local player: any = nil
local partner: any = nil
local partner_inv: number? = nil
local player_inv: number? = nil
local wait_ticks = 0
local chosen_vehicle: any = nil
local moved_hash = 0
local inv_guid: buffer? = nil
local mount_guid: buffer? = nil

vise.on_tick(function(_dt: number)
	if phase >= 90 then
		return
	end
	if not vise.native.available() then
		say("RP probe: natives unavailable")
		phase = 90
		return
	end

	if phase == 0 then
		local ok_player, ped = native("PLAYER::PLAYER_PED_ID", "->h")
		local ok_partner, mate = native("PLAYER::_GET_PARTNER_PED", "->h")
		if not (ok_player and exists(ped) and ok_partner and exists(mate)) then
			return
		end
		player = ped
		partner = mate
		partner_inv = inventory_id("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", partner)
		player_inv = inventory_id("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", player)
		say(string.format("RP probe: ready partner_inv=%s player_inv=%s", tostring(partner_inv), tostring(player_inv)))
		phase = 1
		wait_ticks = 0
		return
	end

	if phase == 1 then
		wait_ticks += 1
		local seated = using_vehicle(player)
		local mate_ride = using_vehicle(partner)
		local last = last_vehicle()
		if last == nil or seated ~= nil or mate_ride ~= nil or dist_to(partner, last) > 4.5 then
			if wait_ticks == 1 or wait_ticks % 90 == 0 then
				say(string.format(
					"RP probe: wait seats p=%s q=%s last=%.1f",
					tostring(seated ~= nil),
					tostring(mate_ride ~= nil),
					if last ~= nil then dist_to(partner, last) else -1
				))
			end
			return
		end
		chosen_vehicle = last
		say(string.format("RP probe: near dist=%.1f boot=%.2f", dist_to(partner, last), boot_ratio(last)))
		phase = 2
		return
	end

	if phase == 2 then
		if partner_inv == nil or chosen_vehicle == nil then
			say("RP probe: missing partner inventory or vehicle")
			phase = 90
			return
		end
		local fallback_guid: buffer? = nil
		local fallback_hash = 0
		for _, hash in HASHES do
			local guid = find_guid(partner_inv, hash)
			if guid ~= nil then
				local hit, _, _, equipped = item_read(partner_inv, guid)
				if hit and equipped ~= 0 then
					inv_guid = guid
					moved_hash = hash
					mount_guid = attach_guid(partner, partner_inv, hash)
					break
				end
				if fallback_guid == nil then
					fallback_guid = guid
					fallback_hash = hash
				end
			end
		end
		if inv_guid == nil and fallback_guid ~= nil then
			inv_guid = fallback_guid
			moved_hash = fallback_hash
			mount_guid = attach_guid(partner, partner_inv, fallback_hash)
		end
		if inv_guid == nil then
			say("RP probe: no partner weapon guid")
			phase = 90
			return
		end
		local hit, hash, slot, equipped = item_read(partner_inv, inv_guid)
		say(string.format(
			"RP probe: inv hash=%X ok=%s slot=%X eq=%d valid=%s wpn_eq=%s type_p=%d type_q=%d",
			hash,
			tostring(hit),
			slot,
			equipped,
			weapon_valid(hash),
			weapon_item_equipped(partner_inv, inv_guid),
			entity_type(player),
			entity_type(partner)
		))
		say("RP probe: guid=" .. guid_hex(inv_guid))
		if mount_guid ~= nil then
			say(string.format(
				"RP probe: attach same=%s guid=%s",
				tostring(guid_same(inv_guid, mount_guid)),
				guid_hex(mount_guid)
			))
		else
			say("RP probe: no attach guid for that weapon")
		end
		phase = 3
		return
	end

	if phase == 3 then
		if inv_guid == nil or partner_inv == nil or chosen_vehicle == nil then
			phase = 90
			return
		end
		local ok, started, out = transfer(partner, chosen_vehicle, partner_inv, inv_guid)
		say(string.format("RP probe: partner inv-guid call_ok=%s started=%s out=%s", tostring(ok), tostring(started), tostring(out)))
		phase = 4
		wait_ticks = 0
		return
	end

	if phase == 4 then
		wait_ticks += 1
		if wait_ticks < 20 then
			return
		end
		local still = partner_inv ~= nil and moved_hash ~= 0 and find_guid(partner_inv, moved_hash) ~= nil
		say(string.format("RP probe: after inv-guid partner_has=%s", tostring(still)))
		if still and mount_guid ~= nil and inv_guid ~= nil and not guid_same(inv_guid, mount_guid) then
			phase = 5
			return
		end
		if still and player_inv ~= nil and chosen_vehicle ~= nil then
			phase = 6
			wait_ticks = 0
			return
		end
		phase = 7
		wait_ticks = 0
		return
	end

	if phase == 5 then
		if mount_guid == nil or partner_inv == nil or chosen_vehicle == nil then
			phase = 6
			return
		end
		local ok, started, out = transfer(partner, chosen_vehicle, partner_inv, mount_guid)
		say(string.format("RP probe: partner attach-guid call_ok=%s started=%s out=%s", tostring(ok), tostring(started), tostring(out)))
		phase = 6
		wait_ticks = 0
		return
	end

	if phase == 6 then
		wait_ticks += 1
		if wait_ticks < 20 then
			return
		end
		if player_inv == nil or chosen_vehicle == nil then
			phase = 7
			wait_ticks = 0
			return
		end
		local player_guid: buffer? = nil
		local player_hash = 0
		local player_fallback: buffer? = nil
		local player_fallback_hash = 0
		for _, hash in HASHES do
			local guid = find_guid(player_inv, hash)
			if guid ~= nil then
				local hit, _, _, equipped = item_read(player_inv, guid)
				if hit and equipped ~= 0 then
					player_guid = guid
					player_hash = hash
					break
				end
				if player_fallback == nil then
					player_fallback = guid
					player_fallback_hash = hash
				end
			end
		end
		if player_guid == nil and player_fallback ~= nil then
			player_guid = player_fallback
			player_hash = player_fallback_hash
		end
		if player_guid == nil then
			say("RP probe: no player weapon guid")
			phase = 7
			wait_ticks = 0
			return
		end
		local _, _, _, player_eq = item_read(player_inv, player_guid)
		local ok, started, out = transfer(player, chosen_vehicle, player_inv, player_guid)
		say(string.format(
			"RP probe: player hash=%X eq=%d wpn_eq=%s call_ok=%s started=%s out=%s",
			player_hash,
			player_eq,
			weapon_item_equipped(player_inv, player_guid),
			tostring(ok),
			tostring(started),
			tostring(out)
		))
		phase = 7
		wait_ticks = 0
		return
	end

	if phase == 7 then
		wait_ticks += 1
		if wait_ticks % 30 ~= 0 then
			return
		end
		local partner_has = partner_inv ~= nil and moved_hash ~= 0 and find_guid(partner_inv, moved_hash) ~= nil
		local trunk_has = false
		if chosen_vehicle ~= nil and moved_hash ~= 0 then
			local inv = inventory_id("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_VEHICLE", chosen_vehicle)
			if inv ~= nil then
				trunk_has = find_guid(inv, moved_hash) ~= nil
			end
		end
		say(string.format(
			"RP probe: after %X partner_has=%s trunk_has=%s boot=%.2f",
			moved_hash,
			tostring(partner_has),
			tostring(trunk_has),
			if chosen_vehicle ~= nil then boot_ratio(chosen_vehicle) else -1
		))
		if wait_ticks > 120 then
			say("RP probe: done")
			phase = 90
		end
	end
end)

vise.log("RP probe: loaded")
