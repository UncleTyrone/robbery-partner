--!strict
-- Robbery Partner
-- Jason or Lucia copies a robbery only after the player starts that action,
-- mirrors the player's drawn weapon, and yields as soon as either of them is
-- fighting or a hostile is close.
--
-- Natives run only from vise.on_tick, each call is in pcall, and handles are
-- checked with vise.native.handle_valid.

local UNARMED = 0xA2719263
local CASH_START_RANGE = 3.5
local SEARCH_RANGE = 18.0
local HOSTILE_RANGE = 12.0

-- GET_CURRENT_PED_WEAPON accepts attach points in mask 0x60F.
local CURRENT_ATTACH_POINTS = { 0, 1, 2, 3, 9, 10 }

-- Slot keys from the 1.0.2.1 inventory notes. Their wheel mapping is not documented.
local SLOT_KEYS = {
	0xA1212100, -- SLOTID_NONE
	0xC4DE1C03, -- SLOTID_TOOL
	0x7A78C04D,
	0x1D2757A5,
	0x2AE8F328,
}

-- SET_CURRENT_PED_WEAPON last argument: 0 and 4 both skip the implementation's
-- `== 1` branch. 4 is the SDK and trainer value.
local EQUIP_LAST_ARG = 4

type PropEntry = {
	hash: string,
	name: string,
	kind: string,
	active: boolean,
	player_only: boolean,
}

-- Catalog hashes are 64-bit and stay strings so they are not rounded.
-- active = seen in a live robbery of that kind. Only the three store cash piles
-- are live-confirmed. Other rows are catalog candidates for the discovery log.
local PROPS: { PropEntry } = {
	{ hash = "0x7B6FEE9FCA26241B", name = "prop_am_com_cash_pile_used_02a", kind = "cash", active = true, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x12607DC663ABA62B", name = "prop_am_com_cash_pile_used_03a", kind = "cash", active = true, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xA58F01EEDEA115E1", name = "prop_am_com_cash_pile_used_04a", kind = "cash", active = true, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x4AC0C875D0CA22B7", name = "prop_am_com_cash_pile_used_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xEFFFD54F1D2716A5", name = "prop_am_com_cash_pile_pocket_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x87404901322AE615", name = "prop_am_com_cash_pile_pocket_01b", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x02F0A54EDC3001D2", name = "prop_am_com_cash_pile_pocket_01d", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x835467D409DEC45F", name = "prop_am_com_cash_pile_pocket_01f", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xA52EB6EE3D6D2989", name = "prop_am_com_cash_pile_pocket_02a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xABBC0CD7075A8806", name = "prop_am_com_cash_clip_pocket_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x1C98EAD6BDF2E1C0", name = "prop_am_com_cash_clip_pocket_01b", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xE80FA4F45C021B76", name = "prop_am_com_cash_envelope_pocket_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xC8EBED70ABE6C7A3", name = "prop_am_com_cash_roll_pocket_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x87F3B035A37F98A9", name = "prop_am_com_cash_cassette_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x96CBFC2474941578", name = "prop_am_com_cash_strap_bagged_01a", kind = "cash", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x6A54FCE6354A2F0D", name = "prop_am_till_01a", kind = "till", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x2F2FFA11161ED137", name = "prop_am_till_03a", kind = "till", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x4306C6398CC9A8B8", name = "prop_am_till_04a", kind = "till", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xAA5B3F6809D4080B", name = "prop_am_till_scanner_01a", kind = "till", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x7D944108AF14F7BD", name = "prop_am_chip_n_pin_01a", kind = "till", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xC18B544F4F8CDEE0", name = "prop_am_display_jeweller_01f", kind = "case", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xD0CBEEC8B2F037C5", name = "prop_am_display_jeweller_01k", kind = "case", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x0BFF230EA48D183A", name = "prop_am_jewel_earring_01b", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x0F9AD4AE26839A80", name = "prop_am_jewel_necklace_02a", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x5F99F9E7ED86C391", name = "prop_am_jewel_watch_01b", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xDC7CE92A3A44B3DE", name = "prop_am_jewel_watch_02a", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xB505089B940112BD", name = "prop_am_jewel_bust_01a", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x6F30E2D2D291506E", name = "prop_am_excon_watch_crowex_01a", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xB5F9F3D6D3969248", name = "prop_am_ld_dis_goldcoin_01a", kind = "jewelry", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xD272163847A7E566", name = "prop_am_com_drugs_acid_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x99B4D5245434442A", name = "prop_am_com_drugs_ecstacy_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x984F3DE9F93EE2CD", name = "prop_am_com_drugs_lean_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x4622341466E1FC28", name = "prop_am_com_drugs_meth_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x4BE895B7477AA36D", name = "prop_am_com_drugs_steroids_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x700A7B9C80F38305", name = "prop_am_com_drugs_coke_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x016D1AEB8A3E48D9", name = "prop_am_com_drugs_coke_bagged_01b", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x6617D8869E9FB710", name = "prop_am_com_drugs_weed_bagged_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xB044A4E8456D5A52", name = "prop_am_weed_bag_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0xA1360BD78B054A34", name = "prop_am_coke_bag_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x67C553ACBD0F2011", name = "prop_am_coke_bale_01a", kind = "drug", active = false, player_only = false }, -- vise-validate: model-hash
	{ hash = "0x5C5DD3FBE570FFE9", name = "prop_am_rob_safe_reinforced_large_01a", kind = "safe", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x2801CE58677FBCA4", name = "prop_am_rob_safe_reinforced_medium_01a", kind = "safe", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0xDD67B85D5B973470", name = "prop_am_rob_lockbox_03a", kind = "safe", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x1BEED6BAC0323AC3", name = "prop_am_rob_lockbox_03b", kind = "safe", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0xD1F781C3A58215FB", name = "prop_am_rob_lockbox_yacht_01b", kind = "safe", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x27BFB245D173436E", name = "prop_am_rob_alarm_silent_01a", kind = "alarm", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x901409D8EE363C81", name = "prop_am_guncase_01a", kind = "gun_case", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0xED6D9CB933D3C6D8", name = "prop_am_guncase_02a", kind = "gun_case", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x6B318B06FA040809", name = "prop_am_guncase_03a", kind = "gun_case", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x789B7D7B870A91CC", name = "prop_am_guncase_06a", kind = "gun_case", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0xCF9658BC3C820DF2", name = "prop_am_guncase_07a", kind = "gun_case", active = false, player_only = true }, -- vise-validate: model-hash
	{ hash = "0x5DBD3577F9C1BDB0", name = "prop_am_counter_gun_display_01a", kind = "gun_case", active = false, player_only = true }, -- vise-validate: model-hash
}

type WeaponEntry = { key: number, category: string }

-- Fallback set from plugins/vise-menu/src/weapon_catalog.hpp. The partner is
-- never granted a weapon; this list is only used to ask what they already own.
local WEAPONS: { WeaponEntry } = {
	{ key = 0x63701876, category = "pistols" },
	{ key = 0x29EB8AE0, category = "pistols" },
	{ key = 0xB46F4EFE, category = "pistols" },
	{ key = 0x362C337E, category = "pistols" },
	{ key = 0x5875B5DC, category = "pistols" },
	{ key = 0x58A6DAA2, category = "pistols" },
	{ key = 0x9FCAD864, category = "pistols" },
	{ key = 0xA0F6D6A7, category = "pistols" },
	{ key = 0x7F0243FE, category = "pistols" },
	{ key = 0x63900E61, category = "revolvers" },
	{ key = 0xB0942FB7, category = "revolvers" },
	{ key = 0x796A1F2A, category = "revolvers" },
	{ key = 0xA96D4140, category = "revolvers" },
	{ key = 0x40C2BFB8, category = "revolvers" },
	{ key = 0x78F78BAD, category = "smgs" },
	{ key = 0x5EA6E528, category = "smgs" },
	{ key = 0x3B209582, category = "smgs" },
	{ key = 0x42A2194A, category = "smgs" },
	{ key = 0x9B877501, category = "smgs" },
	{ key = 0xEDDA1BF8, category = "smgs" },
	{ key = 0x241C85A2, category = "smgs" },
	{ key = 0x817F229B, category = "smgs" },
	{ key = 0x73C0E6BD, category = "shotguns" },
	{ key = 0xF238661C, category = "shotguns" },
	{ key = 0x2E40179C, category = "shotguns" },
	{ key = 0xA4C51AAE, category = "shotguns" },
	{ key = 0x218CBD7D, category = "shotguns" },
	{ key = 0x8A47693C, category = "shotguns" },
	{ key = 0x62315124, category = "shotguns" },
	{ key = 0x6EE185AC, category = "shotguns" },
	{ key = 0xDD26FA33, category = "shotguns" },
	{ key = 0x3A7F4DE1, category = "shotguns" },
	{ key = 0xF6A49C8C, category = "shotguns" },
	{ key = 0xE33BF980, category = "shotguns" },
	{ key = 0xD20C3144, category = "rifles" },
	{ key = 0x298D4E30, category = "rifles" },
	{ key = 0x1CDD313E, category = "rifles" },
	{ key = 0x01B42DD9, category = "rifles" },
	{ key = 0x5DD5E66D, category = "rifles" },
	{ key = 0xB371B958, category = "rifles" },
	{ key = 0xE685E32F, category = "rifles" },
	{ key = 0xACBF3E81, category = "rifles" },
	{ key = 0xCF339C0D, category = "rifles" },
	{ key = 0x77080F3E, category = "rifles" },
	{ key = 0x5694B416, category = "rifles" },
	{ key = 0xA13BCF8E, category = "rifles" },
	{ key = 0xF6F083A9, category = "snipers" },
	{ key = 0x2F824957, category = "snipers" },
	{ key = 0x13A8DC79, category = "snipers" },
	{ key = 0x3DB03763, category = "snipers" },
	{ key = 0xC4E9D4ED, category = "snipers" },
	{ key = 0xD1882243, category = "heavy" },
	{ key = 0xF2FB85F4, category = "heavy" },
	{ key = 0x9C7767FE, category = "heavy" },
	{ key = 0x7115D13A, category = "heavy" },
	{ key = 0x1FEF3CBD, category = "heavy" },
	{ key = 0x9A605B86, category = "heavy" },
	{ key = 0xCECD88AB, category = "heavy" },
	{ key = 0xF591E1D5, category = "heavy" },
	{ key = 0x5DDF8E20, category = "heavy" },
	{ key = 0x82ACE2D4, category = "explosives" },
	{ key = 0xC24E18BF, category = "explosives" },
	{ key = 0x517AB3F0, category = "explosives" },
	{ key = 0x25EAE03C, category = "explosives" },
	{ key = 0xA856495A, category = "melee" },
	{ key = 0x29E48687, category = "melee" },
	{ key = 0x304358ED, category = "melee" },
	{ key = 0xE9578D10, category = "melee" },
	{ key = 0x8D6185FC, category = "melee" },
	{ key = 0x98E79C22, category = "melee" },
	{ key = 0xF59F9D17, category = "melee" },
	{ key = 0xD5B28DE0, category = "melee" },
	{ key = 0x92B24A47, category = "melee" },
	{ key = 0x4969611C, category = "melee" },
	{ key = 0xD39BACD9, category = "melee" },
	{ key = 0xEC26DA4A, category = "melee" },
	{ key = 0xBB98E9A9, category = "melee" },
	{ key = 0x1F1A340C, category = "melee" },
	{ key = 0x6B992EEE, category = "melee" },
	{ key = 0xED6E6008, category = "melee" },
	{ key = 0x72E7B75C, category = "melee" },
	{ key = 0x2EDAFB4B, category = "melee" },
	{ key = 0xDC972F17, category = "melee" },
	{ key = 0x25DCBACC, category = "melee" },
	{ key = 0xFB1F3128, category = "melee" },
	{ key = 0x027DF103, category = "melee" },
	{ key = 0x44B3E022, category = "melee" },
	{ key = 0xA17B7528, category = "melee" },
	{ key = 0x3DEF9F33, category = "melee" },
	{ key = 0xC64CC482, category = "melee" },
	{ key = 0x8A545EC9, category = "melee" },
	{ key = 0x6531E559, category = "melee" },
}

local ZERO_HANDLE = string.rep("\0", 16)

local state = "idle"
local our_task = false
local last_player_weapon: number? = nil
local started_kind: string? = nil
local claimed_by_player: string? = nil
local logged_offline = false
local logged_first_tick = false
local seen_props: { [string]: boolean } = {}
local discovery_logged_this_tick = false
local tracked_cash: { [string]: { hash: string, x: number, y: number, z: number } } = {}

local hud_state = "idle"
local hud_detail = "waiting"

local function native(name: string, signature: string, ...: any): (boolean, ...any)
	return pcall(vise.native.call, name, signature, ...)
end

local function hash_text(value: any): string
	if type(value) == "string" then
		local text = string.upper(value)
		if string.sub(text, 1, 2) ~= "0X" then
			text = "0X" .. text
		end
		return text
	end
	if type(value) == "number" then
		return string.format("0X%X", value)
	end
	return ""
end

local function same_hash(a: any, b: any): boolean
	local left = hash_text(a)
	local right = hash_text(b)
	return left ~= "" and left == right
end

local function valid(handle: any): boolean
	return vise.native.handle_valid(handle)
end

local function exists(handle: any): boolean
	if not valid(handle) then
		return false
	end
	local ok, present = native("ENTITY::DOES_ENTITY_EXIST", "h->b", handle)
	return ok and present == true
end

local function coords(handle: any): (number?, number?, number?)
	local ok, x, y, z = native("ENTITY::GET_ENTITY_COORDS", "h,b->v3", handle, true)
	if ok and type(x) == "number" and type(y) == "number" and type(z) == "number" then
		return x, y, z
	end
	return nil, nil, nil
end

local function distance(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
	local dx = ax - bx
	local dy = ay - by
	local dz = az - bz
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function selected_weapon(ped: any): number?
	local ok, hash = native("WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", ped)
	if ok and type(hash) == "number" then
		return hash
	end
	return nil
end

local function owns_weapon(ped: any, weapon: number): boolean
	local ok, owned = native("WEAPON::HAS_PED_GOT_WEAPON", "h,u32,i32,b->b", ped, weapon, 0, false)
	return ok and owned == true
end

local function weapon_group(weapon: number): number?
	local ok, group = native("WEAPON::GET_WEAPONTYPE_GROUP", "u32->i32", weapon)
	if ok and type(group) == "number" then
		return group
	end
	return nil
end

local function category_of(weapon: number): string?
	for _, entry in WEAPONS do
		if entry.key == weapon then
			return entry.category
		end
	end
	return nil
end

local function current_at(ped: any, attach: number): number?
	local out = buffer.create(4)
	local ok, read = native("WEAPON::GET_CURRENT_PED_WEAPON", "h,buf,i32,b->b", ped, out, attach, false)
	if ok and read == true then
		return buffer.readu32(out, 0)
	end
	return nil
end

local function slot_weapon(ped: any, slot: number): number?
	local ok, hash = native("WEAPON::GET_PED_WEAPONTYPE_IN_SLOT", "h,u64->u32", ped, slot)
	if ok and type(hash) == "number" then
		return hash
	end
	return nil
end

local function closest_of(hash: string, x: number, y: number, z: number, skip: string?): any
	local ok, handle = native(
		"OBJECT::GET_CLOSEST_OBJECT_OF_TYPE",
		"v3,f32,u64,b,b->h",
		x,
		y,
		z,
		SEARCH_RANGE,
		hash,
		false,
		false
	)
	if not ok or not exists(handle) then
		return nil
	end
	if skip ~= nil and handle == skip then
		return nil
	end
	local model_ok, model = native("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)
	local model_text = hash_text(model)
	-- A zero or unread model is not evidence against the closest-of-type result.
	if model_ok and model_text ~= "" and model_text ~= "0X0" and model_text ~= "0X0000000000000000" and not same_hash(model, hash) then
		return nil
	end
	return handle
end

local function damaged_by(entity: any, ped: any): boolean
	local ok, hit = native("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ENTITY", "h,h,b,b->b", entity, ped, true, true)
	return ok and hit == true
end

local function fully_looted(entity: any): boolean
	local ok, looted = native("ENTITY::_IS_ENTITY_FULLY_LOOTED", "h->b", entity)
	return ok and looted == true
end

local function loot_mode(): number
	local saved = vise.storage.get("loot_task_mode")
	if type(saved) == "number" and saved >= 0 and saved <= 2 and saved == math.floor(saved) then
		return saved
	end
	-- Mode must be 0, 1, or 2. The exe has no script call site that names which
	-- value the robbery scripts pass. 0 is the first legal value.
	return 0
end

local function clear_our_task(partner: any)
	if not our_task or not valid(partner) then
		our_task = false
		return
	end
	native("TASK::_CLEAR_SPECIFIC_PED_TASK", "h->", partner)
	our_task = false
end

local function ped_threatened(ped: any, other: any): boolean
	if not valid(ped) then
		return false
	end
	local ok_shoot, shooting = native("PED::IS_PED_SHOOTING", "h->b", ped)
	if ok_shoot and shooting == true then
		return true
	end
	local ok_melee, melee = native("PED::IS_PED_IN_MELEE_COMBAT", "h->b", ped)
	if ok_melee and melee == true then
		return true
	end
	if valid(other) then
		local ok_combat, fighting = native("PED::IS_PED_IN_COMBAT", "h,h->b", ped, other)
		if ok_combat and fighting == true then
			return true
		end
	end
	local ok_hurt, hurt = native("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED", "h->b", ped)
	if ok_hurt and hurt == true then
		return true
	end
	local x, y, z = coords(ped)
	if x ~= nil and y ~= nil and z ~= nil then
		local ok_near, hostile = native("PED::IS_ANY_HOSTILE_PED_NEAR_POINT", "h,v3,f32->b", ped, x, y, z, HOSTILE_RANGE)
		if ok_near and hostile == true then
			return true
		end
	end
	return false
end

local function threatened(player: any, partner: any): boolean
	return ped_threatened(player, partner) or ped_threatened(partner, player)
end

local function log_weapon_read(player: any, partner: any, weapon: number)
	local attach_bits = {}
	for _, attach in CURRENT_ATTACH_POINTS do
		local hash = current_at(player, attach)
		table.insert(attach_bits, string.format("%d=%s", attach, hash and string.format("0x%X", hash) or "none"))
	end
	local slot_bits = {}
	for _, slot in SLOT_KEYS do
		local hash = slot_weapon(player, slot)
		table.insert(slot_bits, string.format("0x%X=%s", slot, hash and string.format("0x%X", hash) or "none"))
	end
	local owned = {}
	local group = weapon_group(weapon)
	for _, entry in WEAPONS do
		if owns_weapon(partner, entry.key) then
			local same_group = group ~= nil and weapon_group(entry.key) == group
			if entry.key == weapon or same_group or category_of(weapon) == entry.category then
				table.insert(owned, string.format("0x%X", entry.key))
			end
		end
	end
	vise.log(
		"Robbery Partner: weapon read selected=0x"
			.. string.format("%X", weapon)
			.. " attach["
			.. table.concat(attach_bits, ",")
			.. "] slots["
			.. table.concat(slot_bits, ",")
			.. "] partner_owned["
			.. table.concat(owned, ",")
			.. "]"
	)
end

local function matching_slot(player: any, weapon: number): number?
	for _, slot in SLOT_KEYS do
		local hash = slot_weapon(player, slot)
		if hash == weapon then
			return slot
		end
	end
	return nil
end

local function fallback_weapon(partner: any, wanted: number): number?
	if owns_weapon(partner, wanted) then
		return wanted
	end
	local want_category = category_of(wanted)
	local want_group = weapon_group(wanted)
	local group_match: number? = nil
	for _, entry in WEAPONS do
		if owns_weapon(partner, entry.key) then
			if want_category ~= nil and entry.category == want_category then
				return entry.key
			end
			if group_match == nil and want_group ~= nil and weapon_group(entry.key) == want_group then
				group_match = entry.key
			end
		end
	end
	return group_match
end

local function mirror_weapon(player: any, partner: any): boolean
	local weapon = selected_weapon(player)
	if weapon == nil then
		return false
	end
	if last_player_weapon == weapon then
		return false
	end
	last_player_weapon = weapon
	log_weapon_read(player, partner, weapon)

	local slot = matching_slot(player, weapon)
	if slot ~= nil then
		vise.log(string.format("Robbery Partner: player slot 0x%X holds 0x%X", slot, weapon))
	else
		vise.log("Robbery Partner: no slot read matched the selected weapon; drawing by hash")
	end

	local choice = weapon
	if weapon ~= UNARMED then
		choice = fallback_weapon(partner, weapon) or 0
		if choice == 0 then
			vise.log("Robbery Partner: partner owns no similar weapon; leaving their loadout alone")
			return false
		end
		if choice ~= weapon then
			vise.log(string.format("Robbery Partner: fallback weapon 0x%X for 0x%X", choice, weapon))
		end
	elseif selected_weapon(partner) == UNARMED then
		return false
	end

	if selected_weapon(partner) == choice then
		return false
	end

	-- Attach point 0 is HAND_PRIMARY and is inside the SET_CURRENT mask 0x3C003.
	native(
		"WEAPON::SET_CURRENT_PED_WEAPON",
		"h,u32,b,i32,b,b,i32->",
		partner,
		choice,
		true,
		0,
		false,
		false,
		EQUIP_LAST_ARG
	)
	state = "mirroring_weapon"
	hud_state = state
	hud_detail = string.format("weapon 0x%X", choice)
	return true
end

local function promote(entry: PropEntry, reason: string)
	if entry.player_only or entry.active then
		return
	end
	entry.active = true
	vise.log("Robbery Partner: activated " .. entry.name .. " (" .. entry.kind .. ") after " .. reason)
end

local function note_seen(entry: PropEntry, handle: any)
	local key = entry.hash
	if seen_props[key] then
		return
	end
	seen_props[key] = true
	-- One discovery line per tick keeps the log under the per-tick cap.
	if discovery_logged_this_tick then
		seen_props[key] = false
		return
	end
	discovery_logged_this_tick = true
	vise.log(
		"Robbery Partner: discovery "
			.. entry.name
			.. " "
			.. entry.hash
			.. " kind="
			.. entry.kind
			.. " active="
			.. tostring(entry.active)
	)
end

local function discover(player: any, px: number, py: number, pz: number)
	for _, entry in PROPS do
		local handle = closest_of(entry.hash, px, py, pz, nil)
		if handle ~= nil then
			note_seen(entry, handle)
			local hx, hy, hz = coords(handle)
			if entry.kind == "cash" and hx ~= nil and hy ~= nil and hz ~= nil then
				tracked_cash[handle] = { hash = entry.hash, x = hx, y = hy, z = hz }
			end
			if damaged_by(handle, player) or fully_looted(handle) then
				if entry.kind == "case" or entry.kind == "till" or entry.kind == "drug" or entry.kind == "cash" then
					promote(entry, "the player started that loot")
					if started_kind == nil and not entry.player_only then
						started_kind = entry.kind
						claimed_by_player = handle
						vise.log("Robbery Partner: player started " .. entry.kind)
					end
				end
			end
		end
	end

	-- A store cash bundle that leaves while the player is within 3.5 m is the cash start signal.
	for handle, mark in tracked_cash do
		local still = closest_of(mark.hash, mark.x, mark.y, mark.z, nil)
		local gone = still == nil or still ~= handle
		if gone then
			local dist = distance(px, py, pz, mark.x, mark.y, mark.z)
			tracked_cash[handle] = nil
			if dist <= CASH_START_RANGE then
				for _, entry in PROPS do
					if entry.hash == mark.hash then
						promote(entry, "a bundle left near the player")
					end
				end
				if started_kind == nil then
					started_kind = "cash"
					claimed_by_player = handle
					vise.log("Robbery Partner: player started cash")
				end
			end
		end
	end
end

local function find_partner_item(partner: any, player: any, kind: string): any
	local qx, qy, qz = coords(partner)
	local px, py, pz = coords(player)
	if qx == nil or qy == nil or qz == nil or px == nil or py == nil or pz == nil then
		return nil
	end
	-- The item the player started on stays reserved even after that prop is gone.
	-- A remaining bundle is the partner's item, not a new claim for the player.
	local player_item = claimed_by_player
	if player_item == nil then
		for _, entry in PROPS do
			if entry.active and entry.kind == kind and not entry.player_only then
				local near_player = closest_of(entry.hash, px, py, pz, nil)
				if near_player ~= nil then
					player_item = near_player
					break
				end
			end
		end
	end
	for _, entry in PROPS do
		if entry.active and entry.kind == kind and not entry.player_only then
			local handle = closest_of(entry.hash, qx, qy, qz, player_item)
			if handle ~= nil and handle ~= player_item and not fully_looted(handle) then
				return handle
			end
		end
	end
	return nil
end

local function issue_loot(partner: any, item: any)
	local mode = loot_mode()
	-- Static check of 0xA7EBF496566D6210: arg2 is a mode in 0..2, arg6 is the
	-- object handle, arg7 is a ped handle (a zero handle resolves to none),
	-- and a float below 0 skips the optional task field.
	native(
		"TASK::_STUFF_ROBBERY_ITEM_FOR_PED",
		"h,i32,u32,i32,i32,h,h,u32,f32,b->",
		partner,
		mode,
		0,
		0,
		0,
		item,
		ZERO_HANDLE,
		0,
		-1.0,
		false
	)
	our_task = true
	state = "mirroring_loot"
	hud_state = state
	hud_detail = "loot " .. tostring(started_kind)
	vise.log("Robbery Partner: partner sent to a different " .. tostring(started_kind) .. " item, mode " .. tostring(mode))
end

local function mirror_loot(player: any, partner: any)
	if started_kind == nil or our_task then
		return
	end
	local item = find_partner_item(partner, player, started_kind)
	if item == nil then
		hud_detail = "waiting for a different " .. started_kind
		return
	end
	issue_loot(partner, item)
end

vise.log("Robbery Partner loaded (natives=" .. tostring(vise.native.available()) .. ")")

vise.on_unload(function(_reason)
	-- The partner handle is not safe to resolve here if natives are already down.
	our_task = false
	state = "idle"
end)

vise.on_tick(function(_dt: number)
	if not logged_first_tick then
		logged_first_tick = true
		if vise.native.available() then
			vise.log("Robbery Partner: tick active (live natives enabled)")
		else
			vise.log("Robbery Partner: tick active (offline mode, natives unavailable)")
		end
	end

	if not vise.native.available() then
		if not logged_offline then
			logged_offline = true
		end
		state = "idle"
		hud_state = state
		hud_detail = "offline"
		return
	end

	local ok_player, player = native("PLAYER::PLAYER_PED_ID", "->h")
	local ok_partner, partner = native("PLAYER::_GET_PARTNER_PED", "->h")
	if not ok_player or not ok_partner or not exists(player) or not exists(partner) then
		state = "idle"
		hud_state = state
		hud_detail = "no partner"
		return
	end

	if threatened(player, partner) then
		state = "yielding"
		hud_state = state
		hud_detail = "yielded to combat"
		clear_our_task(partner)
		return
	end

	discovery_logged_this_tick = false
	local px, py, pz = coords(player)
	if px ~= nil and py ~= nil and pz ~= nil then
		discover(player, px, py, pz)
	end

	local swapped = mirror_weapon(player, partner)
	if started_kind ~= nil then
		mirror_loot(player, partner)
	elseif not swapped and state ~= "mirroring_loot" then
		state = "idle"
		hud_state = state
		hud_detail = "watching"
	end
end)

vise.ui.on_menu(function()
	vise.ui.window("Robbery Partner", function()
		vise.ui.text("State: " .. hud_state)
		vise.ui.text(hud_detail)
		vise.ui.text("Loot starts only after the player starts it.")
		vise.ui.text("Combat cancels this mod's task.")
	end, {
		x = 48,
		y = 48,
		w = 320,
		h = 150,
		bg = { 0.08, 0.06, 0.14, 0.92 },
	})
end)

vise.ui.on_hud(function()
	vise.ui.draw_rect(24, 24, 280, 52, 0.08, 0.06, 0.14, 0.85, 8.0)
	vise.ui.draw_text(36, 32, "Robbery Partner  " .. hud_state, 0.98, 0.62, 0.86, 1.0)
	vise.ui.draw_text(36, 52, hud_detail, 0.94, 0.96, 1.00, 1.0)
end)
