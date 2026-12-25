--!strict
-- Robbery Partner
-- Jason or Lucia help with a robbery after the player starts a job, and they
-- also take loose cash, loose drugs, and loose carry bags that are already
-- within reach. Defense stays in charge.
--
-- Natives run only from vise.on_tick, each call is in pcall, and handles are
-- checked with vise.native.handle_valid.

local UNARMED = 0xA2719263
-- GET_CURRENT_PED_WEAPON attach 0 reports this with empty hands on 1.0.2.1.
-- GET_SELECTED_PED_WEAPON can return 0 for the same empty hands.
local UNARMED_HANDS = 0x5595784F
local STICKY_WEAPON = 0x25EAE03C
local STICKY_AMMO = 0xF84B15C2
local CARRY_CONFIG = 0xF381087C
local CASH_START_RANGE = 3.5
local LOOSE_RANGE = 8.0
local SEARCH_RANGE = 18.0
local VAULT_RANGE = 12.0
local HOSTILE_RANGE = 12.0
local PLAYER_CLAIM_RANGE = 1.8
local STOW_RANGE = 4.5
local JOB_TIMEOUT = 12.0
local BOOT_DOOR = 5
local PAUSE_KEY = "F8"
local HUD_KEY = "F7"
local SCAN_IDLE = 0.35
local HUD_W = 348
local HUD_H = 58
local HUD_MARGIN = 24
local MENU_W = 420
local MENU_H = 560
local MENU_ID = "robbery_partner"

-- GET_CURRENT_PED_WEAPON accepts attach points in mask 0x60F.
local CURRENT_ATTACH_POINTS = { 0, 1, 2, 3, 9, 10 }

-- SET_CURRENT_PED_WEAPON last argument: 0 and 4 both skip the implementation's
-- `== 1` branch. 4 is the SDK and trainer value.
local EQUIP_LAST_ARG = 4

-- Vault door model hashes published by OpenVault and used by vault-sticky-bombs.
local VAULT_MODELS = { "0x88F8E77793317CE0", "0xEE9320A659DC5F42" } -- vise-validate: model-hash

-- Van models from the VISE vehicle catalog. Rear doors are script indices 2, 3, and 5.
local VAN_MODELS = {
	"0xEFBDE46D13A6E565", -- boxville -- vise-validate: model-hash
	"0x6D2E53BDC0867BE1", -- burrito -- vise-validate: model-hash
	"0x21D5061307A28EDC", -- journey -- vise-validate: model-hash
	"0xAFB9906D03F76A66", -- minivan -- vise-validate: model-hash
	"0xF1F7FF01F23FE089", -- rumpo -- vise-validate: model-hash
	"0xFBE64412FD712CE6", -- speedo -- vise-validate: model-hash
	"0x17CBD2686317A450", -- taco -- vise-validate: model-hash
	"0x9694FFEC76339500", -- youga2 -- vise-validate: model-hash
	"0x96E180FBD7265F71", -- yougaxl -- vise-validate: model-hash
}
local VAN_REAR_DOORS = { 2, 3, 5 }

type PropEntry = {
	hash: string,
	name: string,
	kind: string,
	active: boolean,
	loose: boolean,
}

-- Catalog hashes are 64-bit and stay strings so they are not rounded.
-- active = seen in a live robbery of that kind. Only the three store cash piles
-- are live-confirmed. Other rows join after the player starts that kind, or
-- after a matching model is found for a loose pickup.
local PROPS: { PropEntry } = {
	{ hash = "0x7B6FEE9FCA26241B", name = "prop_am_com_cash_pile_used_02a", kind = "cash", active = true, loose = true }, -- vise-validate: model-hash
	{ hash = "0x12607DC663ABA62B", name = "prop_am_com_cash_pile_used_03a", kind = "cash", active = true, loose = true }, -- vise-validate: model-hash
	{ hash = "0xA58F01EEDEA115E1", name = "prop_am_com_cash_pile_used_04a", kind = "cash", active = true, loose = true }, -- vise-validate: model-hash
	{ hash = "0x4AC0C875D0CA22B7", name = "prop_am_com_cash_pile_used_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xEFFFD54F1D2716A5", name = "prop_am_com_cash_pile_pocket_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x87404901322AE615", name = "prop_am_com_cash_pile_pocket_01b", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x02F0A54EDC3001D2", name = "prop_am_com_cash_pile_pocket_01d", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x835467D409DEC45F", name = "prop_am_com_cash_pile_pocket_01f", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xA52EB6EE3D6D2989", name = "prop_am_com_cash_pile_pocket_02a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xABBC0CD7075A8806", name = "prop_am_com_cash_clip_pocket_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x1C98EAD6BDF2E1C0", name = "prop_am_com_cash_clip_pocket_01b", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xE80FA4F45C021B76", name = "prop_am_com_cash_envelope_pocket_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xC8EBED70ABE6C7A3", name = "prop_am_com_cash_roll_pocket_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x87F3B035A37F98A9", name = "prop_am_com_cash_cassette_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x96CBFC2474941578", name = "prop_am_com_cash_strap_bagged_01a", kind = "cash", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x6A54FCE6354A2F0D", name = "prop_am_till_01a", kind = "till", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x2F2FFA11161ED137", name = "prop_am_till_03a", kind = "till", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x4306C6398CC9A8B8", name = "prop_am_till_04a", kind = "till", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xAA5B3F6809D4080B", name = "prop_am_till_scanner_01a", kind = "till", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x7D944108AF14F7BD", name = "prop_am_chip_n_pin_01a", kind = "till", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xC18B544F4F8CDEE0", name = "prop_am_display_jeweller_01f", kind = "case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xD0CBEEC8B2F037C5", name = "prop_am_display_jeweller_01k", kind = "case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x0BFF230EA48D183A", name = "prop_am_jewel_earring_01b", kind = "jewelry", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x0F9AD4AE26839A80", name = "prop_am_jewel_necklace_02a", kind = "jewelry", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x5F99F9E7ED86C391", name = "prop_am_jewel_watch_01b", kind = "jewelry", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xDC7CE92A3A44B3DE", name = "prop_am_jewel_watch_02a", kind = "jewelry", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xB505089B940112BD", name = "prop_am_jewel_bust_01a", kind = "jewelry", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x360397FB34859800", name = "prop_am_jewel_bust_01b", kind = "jewelry", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xAF86E0A79BD1E643", name = "prop_am_jewel_bust_01c", kind = "jewelry", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x6BC3A79733DE9934", name = "prop_am_jewel_bust_02a", kind = "jewelry", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x2D1AFEA141BA7EF0", name = "prop_am_jewel_bust_02b", kind = "jewelry", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x6F30E2D2D291506E", name = "prop_am_excon_watch_crowex_01a", kind = "jewelry", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xB5F9F3D6D3969248", name = "prop_am_ld_dis_goldcoin_01a", kind = "jewelry", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xD272163847A7E566", name = "prop_am_com_drugs_acid_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x99B4D5245434442A", name = "prop_am_com_drugs_ecstacy_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x984F3DE9F93EE2CD", name = "prop_am_com_drugs_lean_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x4622341466E1FC28", name = "prop_am_com_drugs_meth_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x4BE895B7477AA36D", name = "prop_am_com_drugs_steroids_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x700A7B9C80F38305", name = "prop_am_com_drugs_coke_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x016D1AEB8A3E48D9", name = "prop_am_com_drugs_coke_bagged_01b", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x53F5C08B01E85891", name = "prop_am_com_drugs_coke_bagged_mymy_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xB70B0947AD626E7B", name = "prop_am_com_drugs_mushrooms_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xFD9524DB2F9E8205", name = "prop_am_com_drugs_pharma_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x6617D8869E9FB710", name = "prop_am_com_drugs_weed_bagged_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xB044A4E8456D5A52", name = "prop_am_weed_bag_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xA1360BD78B054A34", name = "prop_am_coke_bag_01a", kind = "drug", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x67C553ACBD0F2011", name = "prop_am_coke_bale_01a", kind = "drug", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x5C5DD3FBE570FFE9", name = "prop_am_rob_safe_reinforced_large_01a", kind = "safe", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x2801CE58677FBCA4", name = "prop_am_rob_safe_reinforced_medium_01a", kind = "safe", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xDD67B85D5B973470", name = "prop_am_rob_lockbox_03a", kind = "safe", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x1BEED6BAC0323AC3", name = "prop_am_rob_lockbox_03b", kind = "safe", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xD1F781C3A58215FB", name = "prop_am_rob_lockbox_yacht_01b", kind = "safe", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xE9599BADF4685266", name = "prop_am_rob_drawers_secure_01b", kind = "safe", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x27BFB245D173436E", name = "prop_am_rob_alarm_silent_01a", kind = "alarm", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x3825D7C90BFC1715", name = "prop_am_cctv_control_01b", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x990EA5E3B64D45F1", name = "prop_am_cctv_control_03a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x830449DEC74A6FF5", name = "prop_am_cctv_control_04a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x0DBB54B0E7CB4895", name = "prop_am_cctv_camera_01a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x2B4C9BB29B6B2FD2", name = "prop_am_cctv_camera_01b", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xE3AE032C9DD1E87F", name = "prop_am_cctv_camera_02a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x3142D7F86EBD196B", name = "prop_am_cctv_camera_03a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xF031198594174B3B", name = "prop_am_cctv_camera_04a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xA106BF227F316DB5", name = "prop_am_cctv_camera_04b", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xED0081B4F2435A9D", name = "prop_am_cctv_camera_06a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x8F4D00657C5FF577", name = "prop_am_cctv_camera_07a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x4B8E332D11BCDE52", name = "prop_am_cctv_camera_07b", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x0851F3CE07336BD8", name = "prop_am_cctv_camera_07c", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x3922D4C307C838DF", name = "prop_am_cctv_camera_08a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x079C51C137F8B7AF", name = "prop_am_cctv_camera_09a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x2FB2CA84ED501FEE", name = "prop_am_cctv_camera_10a", kind = "cctv", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x901409D8EE363C81", name = "prop_am_guncase_01a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xED6D9CB933D3C6D8", name = "prop_am_guncase_02a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x6B318B06FA040809", name = "prop_am_guncase_03a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x789B7D7B870A91CC", name = "prop_am_guncase_06a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xCF9658BC3C820DF2", name = "prop_am_guncase_07a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x5DBD3577F9C1BDB0", name = "prop_am_counter_gun_display_01a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x015023BAD580CA43", name = "prop_am_counter_gun_display_01c", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x705D359B169B5028", name = "prop_am_counter_gun_display_01d", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x0C788023FECCE5A6", name = "prop_am_counter_gun_display_02a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0x724AB36B76B48BD6", name = "prop_am_counter_gun_display_03a", kind = "gun_case", active = false, loose = false }, -- vise-validate: model-hash
	{ hash = "0xCC8B2EC5037E818D", name = "prop_am_con_bag_player_duffle_01a", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x4D909A320E77B99F", name = "prop_am_con_bag_player_fish_cooler_01a", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x827A349806C19EF8", name = "prop_am_con_bag_player_grocery_01a", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x57147A01FDD70491", name = "prop_am_con_bag_player_rucksack_01a", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xA434C469BDE52514", name = "prop_am_con_bag_player_shopping_01a", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0x3BE1B08615FBF1CE", name = "prop_am_con_bag_player_store_01b", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
	{ hash = "0xA38DFF890CB1E259", name = "prop_am_con_bag_player_dodo_01a", kind = "bag", active = false, loose = true }, -- vise-validate: model-hash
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
local BAG_SLOTS = {
	vise.joaat("human_duffle_back"),
	vise.joaat("human_rucksack_back"),
}

local SECURITY_KINDS = { cctv = true, alarm = true, safe = true }
local LOOT_KINDS = { cash = true, till = true, drug = true, case = true, jewelry = true, gun_case = true, bag = true }
local STORE_KINDS = { cash = true, till = true, drug = true, case = true, jewelry = true, gun_case = true, van = true }

local state = "idle"
local our_task = false
local job_handle: any = nil
local job_kind: string? = nil
local job_age = 0.0
local last_player_weapon: string? = nil
local loadout_issued = false
local loadout_wait_logged = false
local started_kind: string? = nil
local claimed_by_player: any = nil
local logged_offline = false
local logged_first_tick = false
local seen_props: { [string]: boolean } = {}
local discovery_logged_this_tick = false
local activate_logged_this_tick = false
local tracked_cash: { [string]: { hash: string, x: number, y: number, z: number } } = {}
local tracked_drugs: { [string]: { hash: string, x: number, y: number, z: number } } = {}
local stow_bag_handle: any = nil
local tiers: { [string]: boolean } = {}
local player_opened: { [string]: boolean } = {}
local player_had_bag = false
local stow_wanted = false
local stow_logged = false
local stow_issued = false
local vault_mod = false
local vault_logged = false
local vault_ammo: number? = nil
local vault_helped: { [string]: boolean } = {}
local vault_opened = false
local van_job: any = nil
local van_logged = false
local vault_door: any = nil
local started_handles: { [string]: boolean } = {}

local hud_state = "idle"
local hud_detail = "waiting"
local hud_icon = "idle"
local scan_age = 0.0
local scanned_once = false
local overlay_logged = false
local icons_ready = false
local icon_canvases: { [string]: number } = {}
local last_status = ""
local status_age = 0.0
local last_player_health: number? = nil
local last_partner_health: number? = nil
local hurt_left = 0.0
local hud_follow_right = true
local menu_dirty = true
local menu_last_raw: string? = nil
local menu_session: string? = nil
local menu_seq = 0
local menu_logged = false

type Config = {
	enabled: boolean,
	show_hud: boolean,
	mirror_weapons: boolean,
	loose_cash: boolean,
	loose_drugs: boolean,
	loose_bags: boolean,
	security_help: boolean,
	loot_help: boolean,
	stow_help: boolean,
	vault_help: boolean,
	search_range: number,
	loose_range: number,
	vault_range: number,
	hostile_range: number,
	stow_range: number,
	job_timeout: number,
	hud_x: number,
	hud_y: number,
}

local cfg: Config = {
	enabled = true,
	show_hud = true,
	mirror_weapons = true,
	loose_cash = true,
	loose_drugs = true,
	loose_bags = true,
	security_help = true,
	loot_help = true,
	stow_help = true,
	vault_help = true,
	search_range = 18.0,
	loose_range = 8.0,
	vault_range = 12.0,
	hostile_range = 12.0,
	stow_range = 4.5,
	job_timeout = 12.0,
	hud_x = 24,
	hud_y = 24,
}

local function native(name: string, signature: string, ...: any): (boolean, ...any)
	return pcall(vise.native.call, name, signature, ...)
end

local function load_bool(key: string, fallback: boolean): boolean
	local value = vise.storage.get(key)
	if type(value) == "boolean" then
		return value
	end
	return fallback
end

local function load_number(key: string, fallback: number, low: number, high: number): number
	local value = vise.storage.get(key)
	if type(value) == "number" and value == value then
		if value < low then
			return low
		end
		if value > high then
			return high
		end
		return value
	end
	return fallback
end

local function apply_ranges()
	SEARCH_RANGE = cfg.search_range
	LOOSE_RANGE = cfg.loose_range
	VAULT_RANGE = cfg.vault_range
	HOSTILE_RANGE = cfg.hostile_range
	STOW_RANGE = cfg.stow_range
	JOB_TIMEOUT = cfg.job_timeout
end

local function load_config()
	cfg.enabled = load_bool("enabled", true)
	cfg.show_hud = load_bool("show_hud", true)
	cfg.mirror_weapons = load_bool("mirror_weapons", true)
	cfg.loose_cash = load_bool("loose_cash", true)
	cfg.loose_drugs = load_bool("loose_drugs", true)
	cfg.loose_bags = load_bool("loose_bags", true)
	cfg.security_help = load_bool("security_help", true)
	cfg.loot_help = load_bool("loot_help", true)
	cfg.stow_help = load_bool("stow_help", true)
	cfg.vault_help = load_bool("vault_help", true)
	cfg.search_range = load_number("search_range", 18.0, 6.0, 40.0)
	cfg.loose_range = load_number("loose_range", 8.0, 3.0, 20.0)
	cfg.vault_range = load_number("vault_range", 12.0, 4.0, 30.0)
	cfg.hostile_range = load_number("hostile_range", 12.0, 4.0, 30.0)
	cfg.stow_range = load_number("stow_range", 4.5, 2.0, 12.0)
	cfg.job_timeout = load_number("job_timeout", 12.0, 4.0, 30.0)
	cfg.hud_x = load_number("hud_x", 24.0, 0.0, 4000.0)
	cfg.hud_y = load_number("hud_y", 24.0, 0.0, 2400.0)
	local saved_follow = vise.storage.get("hud_follow_right")
	local saved_x = vise.storage.get("hud_x")
	local saved_y = vise.storage.get("hud_y")
	if type(saved_follow) == "boolean" then
		hud_follow_right = saved_follow
	elseif type(saved_x) == "number" and (saved_x ~= 24 or (type(saved_y) == "number" and saved_y ~= 24)) then
		hud_follow_right = false
	else
		-- The old default sat on the left, under the Rebar FPS card.
		hud_follow_right = true
	end
	apply_ranges()
end

local function save_config()
	vise.storage.set("enabled", cfg.enabled)
	vise.storage.set("show_hud", cfg.show_hud)
	vise.storage.set("mirror_weapons", cfg.mirror_weapons)
	vise.storage.set("loose_cash", cfg.loose_cash)
	vise.storage.set("loose_drugs", cfg.loose_drugs)
	vise.storage.set("loose_bags", cfg.loose_bags)
	vise.storage.set("security_help", cfg.security_help)
	vise.storage.set("loot_help", cfg.loot_help)
	vise.storage.set("stow_help", cfg.stow_help)
	vise.storage.set("vault_help", cfg.vault_help)
	vise.storage.set("search_range", cfg.search_range)
	vise.storage.set("loose_range", cfg.loose_range)
	vise.storage.set("vault_range", cfg.vault_range)
	vise.storage.set("hostile_range", cfg.hostile_range)
	vise.storage.set("stow_range", cfg.stow_range)
	vise.storage.set("job_timeout", cfg.job_timeout)
	vise.storage.set("hud_x", cfg.hud_x)
	vise.storage.set("hud_y", cfg.hud_y)
	vise.storage.set("hud_follow_right", hud_follow_right)
	menu_dirty = true
	apply_ranges()
end

local function reset_config()
	cfg.enabled = true
	cfg.show_hud = true
	cfg.mirror_weapons = true
	cfg.loose_cash = true
	cfg.loose_drugs = true
	cfg.loose_bags = true
	cfg.security_help = true
	cfg.loot_help = true
	cfg.stow_help = true
	cfg.vault_help = true
	cfg.search_range = 18.0
	cfg.loose_range = 8.0
	cfg.vault_range = 12.0
	cfg.hostile_range = 12.0
	cfg.stow_range = 4.5
	cfg.job_timeout = 12.0
	cfg.hud_x = 24
	cfg.hud_y = 24
	hud_follow_right = true
	save_config()
end

load_config()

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

local function model_of(handle: any): any
	local ok, model = native("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)
	if ok then
		return model
	end
	return nil
end

local function model_matches(handle: any, hash: string): boolean
	local model = model_of(handle)
	local text = hash_text(model)
	if text == "" or text == "0X0" or text == "0X0000000000000000" then
		return false
	end
	return same_hash(model, hash)
end

local function is_unarmed(hash: number?): boolean
	return hash == nil or hash == 0 or hash == UNARMED or hash == UNARMED_HANDS
end

local function current_at(ped: any, attach: number): number?
	local out = buffer.create(4)
	local ok, read = native("WEAPON::GET_CURRENT_PED_WEAPON", "h,buf,i32,b->b", ped, out, attach, false)
	if ok and read == true then
		return buffer.readu32(out, 0)
	end
	return nil
end

local function selected_weapon(ped: any): number?
	local ok, hash = native("WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", ped)
	if ok and type(hash) == "number" and hash ~= 0 then
		return hash
	end
	-- Live reads have returned 0 while the hand attach point still held the weapon.
	local held = current_at(ped, 0)
	if held ~= nil then
		return held
	end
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

-- GET_PED_WEAPONTYPE_IN_SLOT reads the slot key as a pointer on 1.0.2.1.
-- Passing the hash faults, so the weapon log does not call it.

local function closest_of(hash: string, x: number, y: number, z: number, skip: any, range: number?): any
	local ok, handle = native(
		"OBJECT::GET_CLOSEST_OBJECT_OF_TYPE",
		"v3,f32,u64,b,b->h",
		x,
		y,
		z,
		range or SEARCH_RANGE,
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
	local model = model_of(handle)
	local model_text = hash_text(model)
	-- A zero or unread model is not evidence against the closest-of-type result.
	if model_text ~= "" and model_text ~= "0X0" and model_text ~= "0X0000000000000000" and not same_hash(model, hash) then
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

local function player_using(entity: any, player: any): boolean
	-- Lockpick, wipe, and alarm-clear are not named by any native. This asks
	-- whether the player is the ped interacting with that world item.
	local ok, used = native("TASK::_IS_WORLD_ITEM_INTERACTED_BY_PED", "h,h->b", entity, player)
	return ok and used == true
end

local function player_started_prop(entity: any, player: any): boolean
	return damaged_by(entity, player) or fully_looted(entity) or player_using(entity, player)
end

local function attached_to_ped(entity: any): boolean
	local ok, attached = native("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_PED", "h->b", entity)
	return ok and attached == true
end

local function attached_to_vehicle(entity: any): boolean
	local ok, attached = native("ENTITY::IS_ENTITY_ATTACHED_TO_ANY_VEHICLE", "h->b", entity)
	return ok and attached == true
end

local function carriable(entity: any): boolean
	local ok, yes = native("TASK::GET_IS_CARRIABLE_ENTITY", "h->b", entity)
	return ok and yes == true
end

local function in_vehicle(ped: any): boolean
	-- Profile name for hash 0xE5D157829F6B52FE. The verified note lists the same call as GET_VEHICLE_PED_IS_IN.
	local ok, vehicle = native("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
	return ok and exists(vehicle)
end

local function slot_bag(ped: any): any
	for _, slot in BAG_SLOTS do
		local ok, bag = native("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h,u32->h", ped, slot)
		if ok and exists(bag) then
			return bag
		end
	end
	return nil
end

local function ped_holds_bag(ped: any, bag: any): boolean
	for _, slot in BAG_SLOTS do
		local ok, held = native("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h,u32->h", ped, slot)
		if ok and held == bag then
			return true
		end
	end
	return false
end

local function free_bag_slot(ped: any): number?
	for _, slot in BAG_SLOTS do
		local ok, bag = native("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h,u32->h", ped, slot)
		if not ok or not exists(bag) then
			return slot
		end
	end
	return nil
end

local function ammo_of(ped: any): number?
	local ok, ammo = native("WEAPON::GET_PED_AMMO_BY_TYPE", "h,u32->i32", ped, STICKY_AMMO)
	if ok and type(ammo) == "number" then
		return ammo
	end
	return nil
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

local function write_handle(params: buffer, offset: number, handle: any)
	buffer.writestring(params, offset, handle, 16)
end

local function clear_our_task(partner: any)
	if not our_task or not valid(partner) then
		our_task = false
		stow_issued = false
		loadout_issued = false
		stow_bag_handle = nil
		job_handle = nil
		job_kind = nil
		job_age = 0
		return
	end
	native("TASK::_CLEAR_SPECIFIC_PED_TASK", "h->", partner)
	our_task = false
	stow_issued = false
	loadout_issued = false
	stow_bag_handle = nil
	job_handle = nil
	job_kind = nil
	job_age = 0
end

local function finish_job()
	our_task = false
	stow_issued = false
	loadout_issued = false
	stow_bag_handle = nil
	job_handle = nil
	job_kind = nil
	job_age = 0
end

local function flag_text(ok: boolean, value: any): string
	if not ok then
		return "err"
	end
	if value == true then
		return "1"
	end
	return "0"
end

local function read_health(ped: any): number?
	local ok, health = native("ENTITY::GET_ENTITY_HEALTH", "h->i32", ped)
	if ok and type(health) == "number" then
		return health
	end
	return nil
end

-- HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED stays set until the game clears it, so a
-- past hit is logged and a health drop is what counts as a recent hit.
local function threat_snapshot(ped: any, other: any, who: string): (string?, string)
	if not valid(ped) then
		return nil, who .. " missing"
	end
	local ok_shoot, shooting = native("PED::IS_PED_SHOOTING", "h->b", ped)
	local ok_melee, melee = native("PED::IS_PED_IN_MELEE_COMBAT", "h->b", ped)
	local ok_combat, fighting = false, false
	if valid(other) then
		ok_combat, fighting = native("PED::IS_PED_IN_COMBAT", "h,h->b", ped, other)
	end
	local ok_hurt, hurt = native("ENTITY::HAS_ENTITY_BEEN_DAMAGED_BY_ANY_PED", "h->b", ped)
	local hostile = false
	local ok_near = false
	local x, y, z = coords(ped)
	if x ~= nil and y ~= nil and z ~= nil then
		ok_near, hostile = native("PED::IS_ANY_HOSTILE_PED_NEAR_POINT", "h,v3,f32->b", ped, x, y, z, HOSTILE_RANGE)
	end
	local reason: string? = nil
	if ok_shoot and shooting == true then
		reason = who .. " shooting"
	elseif ok_melee and melee == true then
		reason = who .. " melee"
	elseif ok_combat and fighting == true then
		reason = who .. " in combat"
	end
	-- A hostile nearby stays in the status log. The partner's own AI handles that defense.
	local detail = string.format(
		"%s shoot=%s melee=%s combat=%s hit=%s hostile=%s",
		who,
		flag_text(ok_shoot, shooting),
		flag_text(ok_melee, melee),
		flag_text(ok_combat, fighting),
		flag_text(ok_hurt, hurt),
		flag_text(ok_near, hostile)
	)
	return reason, detail
end

local function threatened(player: any, partner: any): (string?, string)
	local player_reason, player_detail = threat_snapshot(player, partner, "player")
	local partner_reason, partner_detail = threat_snapshot(partner, player, "partner")
	local reason = player_reason or partner_reason
	if reason == nil and hurt_left > 0 then
		reason = "recent hit"
	end
	return reason, player_detail .. "; " .. partner_detail
end

local function report_status(message: string, dt: number)
	status_age += dt
	if message == last_status and status_age < 5 then
		return
	end
	status_age = 0
	last_status = message
	local line = "Robbery Partner: " .. message
	if #line > 256 then
		line = string.sub(line, 1, 256)
	end
	vise.log(line)
end

local function log_weapon_read(player: any, partner: any, weapon: number)
	local attach_bits = {}
	for _, attach in CURRENT_ATTACH_POINTS do
		local hash = current_at(player, attach)
		table.insert(attach_bits, string.format("%d=%s", attach, hash and string.format("0x%X", hash) or "none"))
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
			.. "] partner_owned["
			.. table.concat(owned, ",")
			.. "]"
	)
end

local function guid_nonzero(guid: buffer): boolean
	for index = 0, 15 do
		if buffer.readu8(guid, index) ~= 0 then
			return true
		end
	end
	return false
end

local function copy_guid(guid: buffer): buffer
	local copy = buffer.create(16)
	buffer.writestring(copy, 0, buffer.readstring(guid, 0, 16), 16)
	return copy
end

local function ped_inventory(ped: any): number?
	local ok, inv = native("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED", "h->i32", ped)
	if ok and type(inv) == "number" and inv ~= -1 then
		local ok_valid, valid_inv = native("INVENTORY::_INVENTORY_GET_INVENTORY_IS_VALID", "i32->b", inv)
		if ok_valid and valid_inv == true then
			return inv
		end
	end
	return nil
end

local function vehicle_inventory(vehicle: any): number?
	local ok, inv = native("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_VEHICLE", "h->i32", vehicle)
	if ok and type(inv) == "number" and inv ~= -1 then
		local ok_valid, valid_inv = native("INVENTORY::_INVENTORY_GET_INVENTORY_IS_VALID", "i32->b", inv)
		if ok_valid and valid_inv == true then
			return inv
		end
	end
	return nil
end

local function item_hash(inv: number, guid: buffer): number?
	local item = buffer.create(0x40)
	local ok, found = native("INVENTORY::INVENTORY_GET_INVENTORY_ITEM", "i32,buf,buf,b->b", inv, guid, item, false)
	if ok and found == true then
		return buffer.readu32(item, 0x10)
	end
	return nil
end

local function guid_for_hash(inv: number, hash: number): buffer?
	-- Root slots are 0..12. A zero slot hash matches the item in any child slot.
	for root = 0, 12 do
		local parent = buffer.create(16)
		local ok_root, found_root =
			native("INVENTORY::_INVENTORY_FIND_GUID_AT_SLOT", "i32,i32,buf->b", inv, root, parent)
		if ok_root and found_root == true and guid_nonzero(parent) then
			local out = buffer.create(16)
			local ok_guid, found_guid = native(
				"INVENTORY::INVENTORY_GET_GUID_FROM_ITEMID",
				"i32,buf,u32,u32,buf->b",
				inv,
				parent,
				hash,
				0,
				out
			)
			if ok_guid and found_guid == true and guid_nonzero(out) then
				return out
			end
		end
	end
	return nil
end

type WheelGun = {
	hash: number,
	guid: buffer?,
}

local function wheel_of(ped: any): { WheelGun }
	local guns: { WheelGun } = {}
	local seen: { [number]: boolean } = {}
	local function add(hash: number?, guid: buffer?)
		if is_unarmed(hash) or seen[hash :: number] then
			return
		end
		seen[hash] = true
		table.insert(guns, { hash = hash, guid = guid })
	end

	local inv = ped_inventory(ped)
	-- Attach points 0..17 are the mounted weapons. GET_CURRENT only accepts mask 0x60F.
	for attach = 0, 17 do
		local guid = buffer.create(16)
		local ok_guid, found =
			native("WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT", "h,buf,i32,b->b", ped, guid, attach, false)
		if ok_guid and found == true and guid_nonzero(guid) and inv ~= nil then
			add(item_hash(inv, guid), copy_guid(guid))
		end
	end
	for _, attach in CURRENT_ATTACH_POINTS do
		add(current_at(ped, attach), nil)
	end
	add(selected_weapon(ped), nil)
	return guns
end

local function wheel_key(guns: { WheelGun }): string
	local hashes = {}
	for _, gun in guns do
		table.insert(hashes, gun.hash)
	end
	table.sort(hashes)
	local bits = {}
	for _, hash in hashes do
		table.insert(bits, string.format("%X", hash))
	end
	return table.concat(bits, ",")
end

local function wheel_has(guns: { WheelGun }, hash: number): boolean
	for _, gun in guns do
		if gun.hash == hash then
			return true
		end
	end
	return false
end

local function wheel_guid(guns: { WheelGun }, hash: number): buffer?
	for _, gun in guns do
		if gun.hash == hash and gun.guid ~= nil then
			return gun.guid
		end
	end
	return nil
end

-- Weapon trunk edits use the gamemodes struct: kind 2, vehicle at +0x10, nested flag 2 at +0x34.
-- The weapon menu leaves the handle at +0x44 empty.
local function transfer_trunk_item(partner: any, vehicle: any, inv: number, guid: buffer): boolean
	local params = buffer.create(0x60)
	buffer.writei32(params, 0x04, 2)
	write_handle(params, 0x10, vehicle)
	buffer.writei32(params, 0x34, 2)
	local out = buffer.create(16)
	local ok, started =
		native("TASK::_TASK_VEHICLE_TRANSFER_INVENTORY_ITEM", "h,buf,i32,buf,buf->b", partner, params, inv, guid, out)
	return ok and started == true
end

local function draw_owned_weapon(player: any, partner: any): boolean
	local weapon = selected_weapon(player)
	if weapon == nil then
		return false
	end
	if is_unarmed(weapon) then
		if is_unarmed(selected_weapon(partner)) then
			return false
		end
		weapon = UNARMED_HANDS
	elseif not owns_weapon(partner, weapon) or selected_weapon(partner) == weapon then
		return false
	end
	native(
		"WEAPON::SET_CURRENT_PED_WEAPON",
		"h,u32,b,i32,b,b,i32->",
		partner,
		weapon,
		true,
		0,
		false,
		false,
		EQUIP_LAST_ARG
	)
	state = "mirroring_weapon"
	hud_state = state
	hud_icon = "weapon"
	hud_detail = string.format("weapon 0x%X", weapon)
	return true
end

local function walk_to_entity(partner: any, target: any)
	native("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", partner, target, 8000, 2.0, 1.0)
	our_task = true
end

local function mirror_weapon(player: any, partner: any): boolean
	if not cfg.mirror_weapons then
		return false
	end
	if in_vehicle(player) or in_vehicle(partner) then
		return false
	end

	local player_wheel = wheel_of(player)
	local partner_wheel = wheel_of(partner)
	local key = wheel_key(player_wheel)
	if last_player_weapon ~= key then
		last_player_weapon = key
		loadout_wait_logged = false
		local weapon = selected_weapon(player)
		if weapon ~= nil then
			log_weapon_read(player, partner, weapon)
		end
		vise.log("Robbery Partner: player wheel " .. (if key == "" then "empty" else key))
	end

	if key == wheel_key(partner_wheel) then
		loadout_wait_logged = false
		return draw_owned_weapon(player, partner)
	end

	local ok_vehicle, vehicle = native("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
	if not ok_vehicle or not exists(vehicle) then
		if not loadout_wait_logged then
			loadout_wait_logged = true
			vise.log("Robbery Partner: wheel differs and no vehicle is available for the trunk")
		end
		hud_icon = "weapon"
		hud_detail = "wheel needs the trunk"
		return false
	end
	local ok_kind, is_vehicle = native("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", vehicle)
	if not ok_kind or is_vehicle ~= true then
		return false
	end
	local qx, qy, qz = coords(partner)
	local vx, vy, vz = coords(vehicle)
	if qx == nil or qy == nil or qz == nil or vx == nil or vy == nil or vz == nil then
		return false
	end
	if distance(qx, qy, qz, vx, vy, vz) > SEARCH_RANGE then
		return false
	end
	if distance(qx, qy, qz, vx, vy, vz) > STOW_RANGE then
		walk_to_entity(partner, vehicle)
		job_kind = "loadout"
		job_handle = vehicle
		job_age = 0
		state = "helping"
		hud_state = state
		hud_icon = "weapon"
		hud_detail = "walking to the trunk"
		return true
	end

	if loadout_issued then
		hud_icon = "weapon"
		hud_detail = "editing loadout at the trunk"
		return true
	end

	local partner_inv = ped_inventory(partner)
	local trunk_inv = vehicle_inventory(vehicle)
	local move_hash: number? = nil
	local move_inv: number? = nil
	local move_guid: buffer? = nil

	-- Put away a wheel weapon the player is not carrying, then take a missing one from the trunk.
	if partner_inv ~= nil then
		for _, gun in partner_wheel do
			if not wheel_has(player_wheel, gun.hash) then
				local guid = gun.guid or guid_for_hash(partner_inv, gun.hash)
				if guid ~= nil then
					move_hash = gun.hash
					move_inv = partner_inv
					move_guid = guid
					break
				end
			end
		end
	end
	if move_guid == nil and trunk_inv ~= nil then
		for _, gun in player_wheel do
			if not wheel_has(partner_wheel, gun.hash) then
				local guid = guid_for_hash(trunk_inv, gun.hash)
				if guid ~= nil then
					move_hash = gun.hash
					move_inv = trunk_inv
					move_guid = guid
					break
				end
			end
		end
	end

	if move_guid == nil or move_inv == nil or move_hash == nil then
		if not loadout_wait_logged then
			loadout_wait_logged = true
			vise.log("Robbery Partner: trunk cannot finish the player wheel; leaving the rest unmatched")
		end
		hud_icon = "weapon"
		hud_detail = "trunk cannot match the wheel"
		return false
	end

	if transfer_trunk_item(partner, vehicle, move_inv, move_guid) then
		our_task = true
		loadout_issued = true
		job_kind = "loadout"
		job_handle = vehicle
		job_age = 0
		state = "helping"
		hud_state = state
		hud_icon = "weapon"
		hud_detail = string.format("trunk 0x%X", move_hash)
		vise.log(string.format("Robbery Partner: partner started a trunk loadout edit for 0x%X", move_hash))
		return true
	end
	vise.log("Robbery Partner: partner could not start the trunk loadout edit")
	return false
end

local function open_tier(name: string, reason: string)
	if tiers[name] then
		return
	end
	tiers[name] = true
	vise.log("Robbery Partner: opened " .. name .. " after " .. reason)
end

local function open_for_kind(kind: string, reason: string)
	-- Store work is one tier. CCTV, alarms, and safes are one higher tier.
	-- Starting any security job opens that whole tier, plus the store work
	-- under it. Starting a register, a case, or cash stays in the store.
	if kind == "cctv" or kind == "alarm" or kind == "safe" then
		player_opened.security = true
		player_opened.loot = true
		open_tier("security", reason)
		open_tier("loot", reason)
	elseif STORE_KINDS[kind] or LOOT_KINDS[kind] then
		player_opened.loot = true
		open_tier("loot", reason)
	end
end

local function promote(entry: PropEntry, reason: string)
	if entry.active then
		return
	end
	entry.active = true
	if activate_logged_this_tick then
		return
	end
	activate_logged_this_tick = true
	vise.log("Robbery Partner: activated " .. entry.name .. " (" .. entry.kind .. ") after " .. reason)
end

local function store_open(): boolean
	return tiers.loot == true or tiers.security == true or tiers.vault == true
end

local function security_open(): boolean
	return tiers.security == true or tiers.vault == true
end

local function activate_open_tiers()
	for _, entry in PROPS do
		if store_open() and (entry.kind == "till" or entry.kind == "case" or entry.kind == "jewelry" or entry.kind == "gun_case" or entry.kind == "drug") then
			promote(entry, "the store tier is open")
		elseif SECURITY_KINDS[entry.kind] and security_open() then
			promote(entry, "the security tier is open")
		end
	end
end

local function note_seen(entry: PropEntry)
	local key = entry.hash
	if seen_props[key] then
		return
	end
	seen_props[key] = true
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

local function security_neighbor(kind: string, px: number, py: number, pz: number): boolean
	for _, entry in PROPS do
		if SECURITY_KINDS[entry.kind] and entry.kind ~= kind then
			if closest_of(entry.hash, px, py, pz, nil) ~= nil then
				return true
			end
		end
	end
	return false
end

local function start_kind(kind: string, handle: any, reason: string)
	if started_kind == nil then
		started_kind = kind
		claimed_by_player = handle
		vise.log("Robbery Partner: player started " .. kind)
	end
	open_for_kind(kind, reason)
	activate_open_tiers()
end

local function loose_kind_on(kind: string): boolean
	if kind == "cash" then
		return cfg.loose_cash
	end
	if kind == "drug" then
		return cfg.loose_drugs
	end
	if kind == "bag" then
		return cfg.loose_bags
	end
	return true
end

local function kind_allowed(kind: string): boolean
	if kind == "cash" or kind == "drug" or kind == "bag" then
		if store_open() then
			-- A store, van, or security job can hold cash and drugs together.
			return cfg.loot_help or loose_kind_on(kind)
		end
		return loose_kind_on(kind)
	end
	if SECURITY_KINDS[kind] then
		return cfg.security_help and security_open()
	end
	if LOOT_KINDS[kind] then
		return cfg.loot_help and store_open()
	end
	return false
end

local function catalog_wanted(entry: PropEntry): boolean
	if entry.kind == "cash" then
		return cfg.loose_cash or cfg.loot_help
	end
	if entry.kind == "drug" then
		return cfg.loose_drugs or cfg.loot_help
	end
	if entry.kind == "bag" then
		return cfg.loose_bags
	end
	if SECURITY_KINDS[entry.kind] then
		return cfg.security_help
	end
	return cfg.loot_help
end

local function discover(player: any, px: number, py: number, pz: number, full: boolean)
	for _, entry in PROPS do
		local scan = catalog_wanted(entry) and (full or entry.active or entry.loose)
		local handle = if scan then closest_of(entry.hash, px, py, pz, nil) else nil
		if handle ~= nil then
			note_seen(entry)
			local hx, hy, hz = coords(handle)
			if entry.kind == "cash" and hx ~= nil and hy ~= nil and hz ~= nil then
				tracked_cash[handle] = { hash = entry.hash, x = hx, y = hy, z = hz }
			end
			if entry.kind == "drug" and entry.loose and hx ~= nil and hy ~= nil and hz ~= nil then
				tracked_drugs[handle] = { hash = entry.hash, x = hx, y = hy, z = hz }
			end
			local model_text = hash_text(model_of(handle))
			local unread = model_text == "" or model_text == "0X0" or model_text == "0X0000000000000000"
			if (model_matches(handle, entry.hash) or unread) and entry.loose and (entry.kind == "cash" or entry.kind == "drug" or entry.kind == "bag") and loose_kind_on(entry.kind) then
				promote(entry, "a loose " .. entry.kind .. " was in reach")
			end
			if player_started_prop(handle, player) and not started_handles[tostring(handle)] then
				local street_camera = entry.kind == "cctv" and string.find(entry.name, "camera", 1, true) ~= nil
				if street_camera and not security_neighbor("cctv", px, py, pz) and not tiers.security then
					-- A street camera by itself is not a store job.
				else
					started_handles[tostring(handle)] = true
					promote(entry, "the player started that loot")
					start_kind(entry.kind, handle, "the player started " .. entry.kind)
				end
			end
		end
	end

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
				start_kind("cash", handle, "a cash bundle left near the player")
			end
		end
	end

	for handle, mark in tracked_drugs do
		local still = closest_of(mark.hash, mark.x, mark.y, mark.z, nil)
		local gone = still == nil or still ~= handle
		if gone then
			local dist = distance(px, py, pz, mark.x, mark.y, mark.z)
			tracked_drugs[handle] = nil
			if dist <= CASH_START_RANGE then
				for _, entry in PROPS do
					if entry.hash == mark.hash then
						promote(entry, "a drug bundle left near the player")
					end
				end
				start_kind("drug", handle, "a drug bundle left near the player")
			end
		end
	end
end

local function usable_item(entry: PropEntry, handle: any, partner: any, px: number, py: number, pz: number): boolean
	if handle == nil or handle == claimed_by_player or fully_looted(handle) then
		return false
	end
	local ok_player, player = native("PLAYER::PLAYER_PED_ID", "->h")
	if ok_player and exists(player) and player_using(handle, player) then
		return false
	end
	local hx, hy, hz = coords(handle)
	local qx, qy, qz = coords(partner)
	if hx ~= nil and hy ~= nil and hz ~= nil and qx ~= nil and qy ~= nil and qz ~= nil then
		local to_player = distance(px, py, pz, hx, hy, hz)
		local to_partner = distance(qx, qy, qz, hx, hy, hz)
		if to_player <= PLAYER_CLAIM_RANGE and to_player < to_partner then
			return false
		end
	end
	if entry.kind == "bag" then
		if attached_to_ped(handle) or attached_to_vehicle(handle) or not carriable(handle) then
			return false
		end
	end
	if entry.loose and (entry.kind == "cash" or entry.kind == "drug" or entry.kind == "jewelry") then
		if attached_to_ped(handle) then
			return false
		end
	end
	return true
end

local function find_partner_item(partner: any, player: any, kinds: { string }): (any, string?)
	local qx, qy, qz = coords(partner)
	local px, py, pz = coords(player)
	if qx == nil or qy == nil or qz == nil or px == nil or py == nil or pz == nil then
		return nil, nil
	end
	for _, kind in kinds do
		if kind_allowed(kind) then
			for _, entry in PROPS do
				if entry.active and entry.kind == kind then
					local range = if entry.loose then LOOSE_RANGE else SEARCH_RANGE
					local handle = closest_of(entry.hash, qx, qy, qz, claimed_by_player, range)
					if handle ~= nil and usable_item(entry, handle, partner, px, py, pz) then
						local vault_only = tiers.vault == true and not entry.loose
						if SECURITY_KINDS[kind] then
							vault_only = vault_only and player_opened.security ~= true
						else
							vault_only = vault_only and player_opened.loot ~= true
						end
						local in_vault = true
						if vault_only then
							in_vault = false
							if vault_door ~= nil and exists(vault_door) then
								local hx, hy, hz = coords(handle)
								local dx, dy, dz = coords(vault_door)
								if hx ~= nil and hy ~= nil and hz ~= nil and dx ~= nil and dy ~= nil and dz ~= nil then
									in_vault = distance(hx, hy, hz, dx, dy, dz) <= VAULT_RANGE
								end
							end
						end
						if in_vault and (not entry.loose or model_matches(handle, entry.hash) or hash_text(model_of(handle)) == "0X0000000000000000") then
							return handle, kind
						end
					end
				end
			end
		end
	end
	return nil, nil
end

local function issue_loot(partner: any, item: any, kind: string)
	local mode = loot_mode()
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
	job_handle = item
	job_kind = kind
	job_age = 0
	state = "helping"
	hud_state = state
	hud_icon = if kind == "safe" or kind == "cctv" or kind == "alarm" then "security" else "loot"
	hud_detail = "loot " .. kind
	if kind == "till" then
		vise.log("Robbery Partner: partner opening a different register, mode " .. tostring(mode))
	else
		vise.log("Robbery Partner: partner sent to a different " .. kind .. " item, mode " .. tostring(mode))
	end
end

local function issue_bag(partner: any, bag: any)
	local slot = free_bag_slot(partner)
	if slot == nil then
		return
	end
	native("TASK::TASK_CARRIABLE", "h,u32,h,u32,i32->", bag, CARRY_CONFIG, partner, slot, 0)
	our_task = true
	job_handle = bag
	job_kind = "bag"
	job_age = 0
	state = "helping"
	hud_state = state
	hud_icon = "bag"
	hud_detail = "carry bag"
	vise.log("Robbery Partner: partner picking up a loose carry bag")
end

local function refresh_job(partner: any)
	if not our_task then
		return
	end
	if job_handle ~= nil and not exists(job_handle) then
		finish_job()
		return
	end
	if job_handle ~= nil and job_kind ~= "stow" and job_kind ~= "van" and job_kind ~= "loadout" and fully_looted(job_handle) then
		finish_job()
		return
	end
	if job_kind == "bag" and slot_bag(partner) ~= nil then
		finish_job()
		return
	end
	if job_kind == "van" and job_handle ~= nil then
		for _, door in VAN_REAR_DOORS do
			local ok_open, open = native("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN", "h,i32->b", job_handle, door)
			local ok_ratio, ratio = native("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", job_handle, door)
			if (ok_open and open == true) or (ok_ratio and type(ratio) == "number" and ratio >= 0.45) then
				finish_job()
				return
			end
		end
	end
	if job_kind == "stow" then
		if stow_bag_handle == nil or not ped_holds_bag(partner, stow_bag_handle) then
			finish_job()
			vise.log("Robbery Partner: partner stowed a bag in the vehicle")
			if slot_bag(partner) == nil then
				stow_wanted = false
				stow_logged = false
			end
		end
		return
	end
	if job_kind == "loadout" then
		local ok_player, player = native("PLAYER::PLAYER_PED_ID", "->h")
		if ok_player and exists(player) and wheel_key(wheel_of(player)) == wheel_key(wheel_of(partner)) then
			finish_job()
			vise.log("Robbery Partner: partner loadout matches the player wheel")
			return
		end
		if not loadout_issued and job_handle ~= nil then
			local qx, qy, qz = coords(partner)
			local vx, vy, vz = coords(job_handle)
			if qx ~= nil and qy ~= nil and qz ~= nil and vx ~= nil and vy ~= nil and vz ~= nil and distance(qx, qy, qz, vx, vy, vz) <= STOW_RANGE then
				finish_job()
			end
		end
		return
	end
end

local function script_name_is_vault(name: string): boolean
	local lower = string.lower(name)
	return string.find(lower, "vault_sticky", 1, true) ~= nil or string.find(lower, "vault-sticky", 1, true) ~= nil
end

local function detect_vault_mod()
	if vault_mod then
		return
	end
	local ok, snap = pcall(function()
		return vise.perf.stats()
	end)
	if ok and type(snap) == "table" and type(snap.scripts) == "table" then
		for _, script in snap.scripts do
			if type(script) == "table" and type(script.name) == "string" and script_name_is_vault(script.name) then
				vault_mod = true
				break
			end
		end
	end
	if vault_mod and not vault_logged then
		vault_logged = true
		vise.log("Robbery Partner: vault-sticky-bombs detected; vault help is on")
	end
end

local function find_vault_door(px: number, py: number, pz: number): any
	for _, hash in VAULT_MODELS do
		local door = closest_of(hash, px, py, pz, nil, VAULT_RANGE)
		if door ~= nil then
			return door
		end
	end
	return nil
end

local function sticky_near_door(ped: any, door: any): boolean
	local dx, dy, dz = coords(door)
	if dx == nil or dy == nil or dz == nil then
		return false
	end
	for _, radius in { 2.5, 5.0, 8.0 } do
		local at = buffer.create(32)
		local ent = buffer.create(32)
		local ok, hit = native(
			"MISC::GET_PROJECTILE_OF_PROJECTILE_TYPE_WITHIN_DISTANCE",
			"h,u32,f32,buf,buf,b,b->b",
			ped,
			STICKY_WEAPON,
			radius,
			at,
			ent,
			true,
			false
		)
		if ok and hit == true then
			local handle = string.sub(buffer.tostring(ent), 1, 16)
			if exists(handle) then
				local bx, by, bz = coords(handle)
				if bx ~= nil and by ~= nil and bz ~= nil and distance(bx, by, bz, dx, dy, dz) <= 5.0 then
					return true
				end
			end
		end
	end
	return false
end

local function plant_second_sticky(partner: any, door: any)
	local dx, dy, dz = coords(door)
	local px, py, pz = coords(partner)
	if dx == nil or dy == nil or dz == nil or px == nil or py == nil or pz == nil then
		return
	end
	local ox = px - dx
	local oy = py - dy
	local len = math.sqrt(ox * ox + oy * oy)
	if len < 0.05 then
		ox, oy, len = 0, 1, 1
	end
	local nx, ny = ox / len, oy / len
	local tx, ty, tz = dx + nx * 0.15, dy + ny * 0.15, dz + 0.35
	native(
		"MISC::SHOOT_SINGLE_BULLET_BETWEEN_COORDS",
		"v3,v3,i32,b,u32,h,b,f32,b->",
		tx + nx * 0.30,
		ty + ny * 0.30,
		tz,
		tx - nx * 0.10,
		ty - ny * 0.10,
		tz,
		0,
		true,
		STICKY_WEAPON,
		partner,
		true,
		-1.0,
		false
	)
	local ammo = ammo_of(partner)
	if ammo ~= nil and ammo >= 1 then
		native("WEAPON::SET_PED_AMMO_BY_TYPE", "h,u32,i32,u32->", partner, STICKY_AMMO, ammo - 1, vise.joaat("set_amount"))
	end
	our_task = true
	job_kind = "vault"
	job_handle = door
	job_age = 0
	state = "helping"
	hud_state = state
	hud_icon = "vault"
	hud_detail = "second vault bomb"
	vise.log("Robbery Partner: partner added the second vault sticky")
end

local function help_vault(player: any, partner: any, px: number, py: number, pz: number): boolean
	if not cfg.vault_help or not vault_mod then
		return false
	end
	local door = find_vault_door(px, py, pz)
	if door == nil then
		vault_door = nil
		vault_ammo = ammo_of(player)
		return false
	end
	vault_door = door
	-- Vault sticky bombs loaded and a door in range: the partner may do the vault
	-- jobs under that door, including cameras, alarms, safes, and the loot behind them.
	open_tier("vault", "the player is at a vault door")
	open_tier("security", "the player is at a vault")
	open_tier("loot", "the player is at a vault")
	activate_open_tiers()

	if vault_opened then
		return false
	end

	local key = tostring(door)
	local ammo = ammo_of(player)
	local dropped_one = vault_ammo ~= nil and ammo ~= nil and vault_ammo - ammo == 1
	if ammo ~= nil then
		vault_ammo = ammo
	end
	if vault_helped[key] then
		return false
	end
	local bomb_there = sticky_near_door(player, door) or sticky_near_door(partner, door)
	if not dropped_one and not bomb_there then
		return false
	end
	local partner_ammo = ammo_of(partner)
	if partner_ammo == nil or partner_ammo < 1 or not owns_weapon(partner, STICKY_WEAPON) then
		hud_detail = "partner has no sticky bomb"
		return false
	end
	local qx, qy, qz = coords(partner)
	local dx, dy, dz = coords(door)
	if qx == nil or qy == nil or qz == nil or dx == nil or dy == nil or dz == nil then
		return false
	end
	if distance(qx, qy, qz, dx, dy, dz) > 2.2 then
		walk_to_entity(partner, door)
		job_kind = "vault"
		job_handle = door
		hud_icon = "vault"
		hud_detail = "walking to the vault"
		return true
	end
	plant_second_sticky(partner, door)
	vault_helped[key] = true
	return true
end

local function door_is_open(vehicle: any, door: number): boolean
	local ok_open, open = native("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN", "h,i32->b", vehicle, door)
	if ok_open and open == true then
		return true
	end
	local ok_ratio, ratio = native("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", vehicle, door)
	return ok_ratio and type(ratio) == "number" and ratio >= 0.45
end

local function find_van(px: number, py: number, pz: number): any
	for _, hash in VAN_MODELS do
		local ok, vehicle = native("VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", px, py, pz, SEARCH_RANGE, hash, 0)
		if ok and exists(vehicle) then
			return vehicle
		end
	end
	return nil
end

local function van_haul_near(px: number, py: number, pz: number): boolean
	for _, entry in PROPS do
		if entry.kind == "drug" or entry.kind == "cash" then
			local handle = closest_of(entry.hash, px, py, pz, nil, SEARCH_RANGE)
			if handle ~= nil and not fully_looted(handle) then
				return true
			end
		end
	end
	return false
end

local function closed_rear_door(van: any): number?
	for _, door in VAN_REAR_DOORS do
		local ok_has, has = native("VEHICLE::_DOES_VEHICLE_HAVE_DOOR", "h,i32->b", van, door)
		if (not ok_has or has == true) and not door_is_open(van, door) then
			return door
		end
	end
	return nil
end

local function help_van(player: any, partner: any, px: number, py: number, pz: number): boolean
	if not cfg.loot_help or our_task then
		return false
	end
	local van = van_job
	if van == nil or not exists(van) then
		van = find_van(px, py, pz)
	end
	if van == nil or not van_haul_near(px, py, pz) then
		return false
	end
	van_job = van
	start_kind("van", van, "a van with cash or drugs was in reach")
	local rear_open = false
	for _, rear in VAN_REAR_DOORS do
		if door_is_open(van, rear) then
			rear_open = true
			break
		end
	end
	if rear_open then
		if not van_logged then
			van_logged = true
			vise.log("Robbery Partner: van rear is open; partner can take the cash or drugs")
		end
		return false
	end
	local door = closed_rear_door(van)
	if door ~= nil then
		local qx, qy, qz = coords(partner)
		local vx, vy, vz = coords(van)
		if qx ~= nil and qy ~= nil and qz ~= nil and vx ~= nil and vy ~= nil and vz ~= nil and distance(qx, qy, qz, vx, vy, vz) > 2.4 then
			walk_to_entity(partner, van)
			job_kind = "van"
			job_handle = van
			state = "helping"
			hud_state = state
			hud_icon = "bag"
			hud_detail = "walking to the van"
			return true
		end
		-- swatraid builds this 0x60 struct with the vehicle in the nested entity at
		-- +0x10, then calls the door task on the ped with door 5 and false.
		local params = buffer.create(0x60)
		buffer.writestring(params, 0x10, van, 16)
		buffer.writei32(params, 0x34, 2)
		local ok, started = native("TASK::_TASK_VEHICLE_DOOR_INTERACT", "h,buf,i32,b->b", partner, params, door, false)
		if not ok or started ~= true then
			hud_detail = "van door did not start"
			return true
		end
		our_task = true
		job_kind = "van"
		job_handle = van
		job_age = 0
		state = "helping"
		hud_state = state
		hud_icon = "bag"
		hud_detail = "opening the van"
		vise.log("Robbery Partner: partner opened van door " .. tostring(door))
		return true
	end
	return false
end

local function boot_open(vehicle: any): boolean
	local ok_open, open = native("VEHICLE::IS_VEHICLE_DOOR_FULLY_OPEN", "h,i32->b", vehicle, BOOT_DOOR)
	if ok_open and open == true then
		return true
	end
	local ok_ratio, ratio = native("VEHICLE::GET_VEHICLE_DOOR_ANGLE_RATIO", "h,i32->f32", vehicle, BOOT_DOOR)
	return ok_ratio and type(ratio) == "number" and ratio >= 0.45
end

-- Same 0x60 interaction the game uses for a carried bag: the vehicle sits in the
-- nested entity at +0x10, kind 3 is at +0x04, and the bag handle is at +0x44.
local function stow_bag(partner: any, vehicle: any, bag: any): boolean
	local params = buffer.create(0x60)
	buffer.writei32(params, 0x04, 3)
	write_handle(params, 0x10, vehicle)
	buffer.writei32(params, 0x34, 2)
	write_handle(params, 0x44, bag)
	local ok, started = native("TASK::_TASK_VEHICLE_STORAGE_INTERACTION", "h,buf->b", partner, params)
	return ok and started == true
end

local function help_stow(player: any, partner: any): boolean
	if not cfg.stow_help then
		return false
	end
	local bag_now = slot_bag(player)
	if bag_now ~= nil then
		player_had_bag = true
	elseif player_had_bag then
		local ok_vehicle, vehicle = native("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
		local px, py, pz = coords(player)
		if ok_vehicle and exists(vehicle) and px ~= nil and py ~= nil and pz ~= nil then
			local vx, vy, vz = coords(vehicle)
			local near = vx ~= nil and vy ~= nil and vz ~= nil and distance(px, py, pz, vx, vy, vz) <= STOW_RANGE
			if near then
				stow_wanted = true
				if boot_open(vehicle) then
					vise.log("Robbery Partner: player stowed a bag by the open boot")
				else
					vise.log("Robbery Partner: player stowed a bag by the vehicle")
				end
			end
		end
		player_had_bag = false
	end
	if not stow_wanted then
		return false
	end
	local partner_bag = slot_bag(partner)
	if partner_bag == nil then
		return false
	end
	local ok_vehicle, vehicle = native("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
	if not ok_vehicle or not exists(vehicle) then
		return false
	end
	local ok_kind, is_vehicle = native("ENTITY::IS_ENTITY_A_VEHICLE", "h->b", vehicle)
	if not ok_kind or is_vehicle ~= true then
		return false
	end
	local qx, qy, qz = coords(partner)
	local vx, vy, vz = coords(vehicle)
	if qx == nil or vx == nil or qy == nil or vy == nil or qz == nil or vz == nil then
		return false
	end
	if distance(qx, qy, qz, vx, vy, vz) > STOW_RANGE then
		walk_to_entity(partner, vehicle)
		job_kind = "stow"
		job_handle = vehicle
		job_age = 0
		state = "helping"
		hud_state = state
		hud_icon = "stow"
		hud_detail = "taking bags to the vehicle"
		return true
	end
	if stow_issued then
		hud_icon = "stow"
		hud_detail = "stowing bags"
		return true
	end
	if stow_bag(partner, vehicle, partner_bag) then
		our_task = true
		stow_issued = true
		stow_bag_handle = partner_bag
		job_kind = "stow"
		job_handle = vehicle
		job_age = 0
		state = "helping"
		hud_state = state
		hud_icon = "stow"
		hud_detail = "stowing bags"
		if not stow_logged then
			stow_logged = true
			vise.log("Robbery Partner: partner started stowing a bag in the vehicle")
		end
		return true
	end
	if not stow_logged then
		stow_logged = true
		vise.log("Robbery Partner: partner could not start the vehicle stow")
	end
	hud_icon = "stow"
	hud_detail = "stow did not start"
	return true
end

local ICON_SIZE = 32

local function put_pixel(pixels: buffer, x: number, y: number, r: number, g: number, b: number, a: number)
	if x < 0 or y < 0 or x >= ICON_SIZE or y >= ICON_SIZE then
		return
	end
	local index = (y * ICON_SIZE + x) * 4
	buffer.writeu8(pixels, index, r)
	buffer.writeu8(pixels, index + 1, g)
	buffer.writeu8(pixels, index + 2, b)
	buffer.writeu8(pixels, index + 3, a)
end

local function fill_disk(pixels: buffer, cx: number, cy: number, radius: number, r: number, g: number, b: number, a: number)
	for y = 0, ICON_SIZE - 1 do
		for x = 0, ICON_SIZE - 1 do
			local dx = x - cx
			local dy = y - cy
			if dx * dx + dy * dy <= radius * radius then
				put_pixel(pixels, x, y, r, g, b, a)
			end
		end
	end
end

local function paint_icon(name: string): buffer
	local pixels = buffer.create(ICON_SIZE * ICON_SIZE * 4)
	fill_disk(pixels, 15, 15, 15, 18, 12, 32, 230)
	if name == "idle" then
		fill_disk(pixels, 15, 15, 8, 250, 160, 210, 255)
		fill_disk(pixels, 15, 15, 3, 20, 16, 28, 255)
	elseif name == "loot" then
		for y = 10, 24 do
			for x = 8, 23 do
				put_pixel(pixels, x, y, 90, 220, 170, 255)
			end
		end
		for x = 11, 20 do
			put_pixel(pixels, x, 8, 250, 210, 90, 255)
			put_pixel(pixels, x, 9, 250, 210, 90, 255)
		end
	elseif name == "security" then
		for y = 8, 24 do
			local width = 4 + math.floor((y - 8) * 0.55)
			for x = 16 - width, 16 + width do
				put_pixel(pixels, x, y, 120, 190, 255, 255)
			end
		end
	elseif name == "bag" then
		for y = 12, 25 do
			for x = 9, 22 do
				put_pixel(pixels, x, y, 230, 170, 80, 255)
			end
		end
		for y = 8, 12 do
			put_pixel(pixels, 12, y, 250, 220, 140, 255)
			put_pixel(pixels, 19, y, 250, 220, 140, 255)
		end
	elseif name == "vault" then
		for y = 7, 25 do
			for x = 9, 22 do
				put_pixel(pixels, x, y, 180, 140, 255, 255)
			end
		end
		fill_disk(pixels, 16, 16, 3, 40, 24, 60, 255)
	elseif name == "stow" then
		for y = 14, 22 do
			for x = 6, 25 do
				put_pixel(pixels, x, y, 90, 200, 230, 255)
			end
		end
		fill_disk(pixels, 11, 23, 3, 230, 230, 230, 255)
		fill_disk(pixels, 21, 23, 3, 230, 230, 230, 255)
	elseif name == "weapon" then
		for x = 6, 24 do
			put_pixel(pixels, x, 14, 240, 240, 240, 255)
			put_pixel(pixels, x, 15, 240, 240, 240, 255)
		end
		for y = 15, 24 do
			put_pixel(pixels, 10, y, 240, 180, 90, 255)
			put_pixel(pixels, 11, y, 240, 180, 90, 255)
		end
	elseif name == "yielding" then
		for y = 7, 24 do
			local width = if y < 16 then 10 else 10 - (y - 16)
			for x = 16 - width, 16 + width do
				put_pixel(pixels, x, y, 255, 90, 110, 255)
			end
		end
	elseif name == "paused" then
		for y = 8, 24 do
			for x = 9, 13 do
				put_pixel(pixels, x, y, 240, 240, 240, 255)
			end
			for x = 18, 22 do
				put_pixel(pixels, x, y, 240, 240, 240, 255)
			end
		end
	else
		fill_disk(pixels, 15, 15, 7, 200, 200, 210, 255)
	end
	return pixels
end

local function ensure_icons()
	if icons_ready then
		return
	end
	icons_ready = true
	for _, name in { "idle", "loot", "security", "bag", "vault", "stow", "weapon", "yielding", "paused" } do
		local id = vise.ui.canvas_create(ICON_SIZE, ICON_SIZE)
		if id ~= nil then
			vise.ui.canvas_update(id, paint_icon(name))
			icon_canvases[name] = id
		end
	end
	if next(icon_canvases) ~= nil then
		vise.log("Robbery Partner: HUD icons ready")
	end
end

local function draw_fallback_icon(x: number, y: number, name: string)
	local r, g, b = 0.98, 0.62, 0.86
	if name == "yielding" then
		r, g, b = 1.0, 0.35, 0.42
	elseif name == "paused" then
		r, g, b = 0.85, 0.85, 0.88
	elseif name == "loot" or name == "bag" then
		r, g, b = 0.40, 0.86, 0.68
	elseif name == "security" or name == "vault" then
		r, g, b = 0.55, 0.72, 1.0
	end
	vise.ui.draw_rect(x, y, 28, 28, r, g, b, 0.95, 6.0)
end

local function choose_kinds(): { string }
	local kinds = {}
	-- Same job the player started comes first. The security tier then adds
	-- cameras, alarms, and safes, plus the store work under it.
	if started_kind ~= nil then
		table.insert(kinds, started_kind)
	end
	if security_open() then
		table.insert(kinds, "safe")
		table.insert(kinds, "cctv")
		table.insert(kinds, "alarm")
	end
	if store_open() then
		table.insert(kinds, "till")
		table.insert(kinds, "cash")
		table.insert(kinds, "case")
		table.insert(kinds, "jewelry")
		table.insert(kinds, "gun_case")
		table.insert(kinds, "drug")
	end
	table.insert(kinds, "drug")
	table.insert(kinds, "cash")
	table.insert(kinds, "bag")
	local ordered = {}
	local seen: { [string]: boolean } = {}
	for _, kind in kinds do
		if not seen[kind] then
			seen[kind] = true
			table.insert(ordered, kind)
		end
	end
	return ordered
end

local function help_jobs(player: any, partner: any)
	if our_task then
		return
	end
	if in_vehicle(partner) or in_vehicle(player) then
		state = "idle"
		hud_state = state
		hud_icon = "idle"
		hud_detail = "in a vehicle"
		return
	end
	if free_bag_slot(partner) ~= nil then
		local item, kind = find_partner_item(partner, player, { "bag" })
		if item ~= nil and kind == "bag" then
			issue_bag(partner, item)
			return
		end
	end
	local item, kind = find_partner_item(partner, player, choose_kinds())
	if item == nil or kind == nil then
		hud_detail = if started_kind ~= nil then "waiting for another job" else "watching"
		return
	end
	if kind == "bag" then
		issue_bag(partner, item)
	else
		issue_loot(partner, item, kind)
	end
end

vise.events.on("vaultbreach.opened", function(_payload)
	vault_mod = true
	vault_opened = true
	vise.log("Robbery Partner: vault door opened")
end)

vise.log("Robbery Partner loaded (natives=" .. tostring(vise.native.available()) .. ")")

vise.on_unload(function(_reason)
	our_task = false
	state = "idle"
end)

local function viewport_size(): (number, number)
	local w, h = vise.ui.viewport_size()
	if type(w) ~= "number" or type(h) ~= "number" then
		return 0, 0
	end
	return w, h
end

local function hud_origin(): (number, number)
	if hud_follow_right then
		local vw, _vh = viewport_size()
		if vw >= HUD_W + HUD_MARGIN * 2 then
			return vw - HUD_W - HUD_MARGIN, HUD_MARGIN
		end
	end
	return cfg.hud_x, cfg.hud_y
end

local function menu_window_origin(): (number, number)
	local vw, vh = viewport_size()
	local x = 48
	local y = HUD_MARGIN + HUD_H + 16
	if vw >= MENU_W + 48 then
		x = vw - MENU_W - HUD_MARGIN
	end
	if vh > 0 and y + MENU_H > vh - 16 then
		y = 24
	end
	return x, y
end

local function next_choice(value: number, choices: { number }): number
	for _, choice in choices do
		if choice > value + 0.05 then
			return choice
		end
	end
	return choices[1]
end

local function menu_toggle(id: string, label: string, description: string, value: boolean): string
	return string.format(
		'{"id":"%s","label":"%s","description":"%s","type":"toggle","value":%s}',
		id,
		label,
		description,
		if value then "true" else "false"
	)
end

local function menu_action(id: string, label: string, description: string): string
	return string.format(
		'{"id":"%s","label":"%s","description":"%s","type":"action"}',
		id,
		label,
		description
	)
end

local function menu_json(): string
	local mode = loot_mode()
	local items = {
		menu_toggle("enabled", "Help with robberies", "Master switch for robbery help.", cfg.enabled),
		menu_toggle("show_hud", "Show HUD", "Status card on the right side of the screen.", cfg.show_hud),
		menu_toggle("mirror_weapons", "Mirror weapon wheel", "Match the player's weapon wheel at the trunk.", cfg.mirror_weapons),
		menu_toggle("loose_cash", "Loose cash", "Pick up loose cash.", cfg.loose_cash),
		menu_toggle("loose_drugs", "Loose drugs", "Pick up loose drugs.", cfg.loose_drugs),
		menu_toggle("loose_bags", "Loose carry bags", "Pick up loose carry bags.", cfg.loose_bags),
		menu_toggle("loot_help", "Store loot", "Registers, cases, jewelry, gun cases, and vans.", cfg.loot_help),
		menu_toggle("security_help", "CCTV, alarms, and safes", "Security help after a camera, alarm, or safe start.", cfg.security_help),
		menu_toggle("stow_help", "Stow bags", "Stow bags after the player stores a bag.", cfg.stow_help),
		menu_toggle("vault_help", "Vault sticky help", "Vault help when vault-sticky-bombs is loaded.", cfg.vault_help),
		menu_action("cycle_search", string.format("Search range: %.0f m", cfg.search_range), "Cycle the catalog search range."),
		menu_action("cycle_loose", string.format("Loose pickup range: %.0f m", cfg.loose_range), "Cycle the loose pickup range."),
		menu_action("cycle_vault", string.format("Vault range: %.0f m", cfg.vault_range), "Cycle the vault search range."),
		menu_action("cycle_hostile", string.format("Hostile range: %.0f m", cfg.hostile_range), "Cycle the hostile range used in the status log."),
		menu_action("cycle_stow", string.format("Stow range: %.1f m", cfg.stow_range), "Cycle the vehicle stow range."),
		menu_action("cycle_timeout", string.format("Job timeout: %.0f s", cfg.job_timeout), "Cycle the partner job timeout."),
		menu_action("cycle_mode", "Loot task mode: " .. tostring(mode), "Cycle robbery loot task mode, 0 to 2."),
		menu_action("hud_right", "Place HUD on the right", "Move the status card to the top right."),
		menu_action("reset", "Reset settings", "Restore the default robbery partner settings."),
	}
	return '{"menus":[{"id":"'
		.. MENU_ID
		.. '","title":"Robbery Partner","description":"Robbery help, loose pickups, and the status card.","items":['
		.. table.concat(items, ",")
		.. "]}]}"
end

local function sync_menu()
	if not menu_dirty then
		return
	end
	if vise.menu == nil or vise.menu.sync == nil then
		return
	end
	local ok = vise.menu.sync(menu_json())
	if ok then
		menu_dirty = false
		if not menu_logged then
			menu_logged = true
			vise.log("Robbery Partner: settings menu registered")
		end
	end
end

local function menu_field(raw: string, key: string): string?
	return string.match(raw, '"' .. key .. '"%s*:%s*"([^"]*)"')
end

local function apply_menu_command(raw: string)
	if menu_field(raw, "menu_id") ~= MENU_ID then
		return
	end
	local session = menu_field(raw, "session")
	local seq_text = string.match(raw, '"seq"%s*:%s*(%d+)')
	local seq = if seq_text ~= nil then tonumber(seq_text) else nil
	if session ~= nil and seq ~= nil and session == menu_session and seq <= menu_seq then
		return
	end
	if session ~= nil then
		menu_session = session
	end
	if seq ~= nil then
		menu_seq = seq
	end
	local item_id = menu_field(raw, "item_id")
	local cmd_type = menu_field(raw, "type")
	if item_id == nil or cmd_type == nil then
		return
	end
	if cmd_type == "toggle" then
		local value_text = string.match(raw, '"value"%s*:%s*(true|false)')
		if value_text == nil then
			return
		end
		local value = value_text == "true"
		if item_id == "enabled" then
			cfg.enabled = value
		elseif item_id == "show_hud" then
			cfg.show_hud = value
		elseif item_id == "mirror_weapons" then
			cfg.mirror_weapons = value
		elseif item_id == "loose_cash" then
			cfg.loose_cash = value
		elseif item_id == "loose_drugs" then
			cfg.loose_drugs = value
		elseif item_id == "loose_bags" then
			cfg.loose_bags = value
		elseif item_id == "loot_help" then
			cfg.loot_help = value
		elseif item_id == "security_help" then
			cfg.security_help = value
		elseif item_id == "stow_help" then
			cfg.stow_help = value
		elseif item_id == "vault_help" then
			cfg.vault_help = value
		else
			return
		end
		save_config()
		return
	end
	if cmd_type ~= "action" then
		return
	end
	if item_id == "cycle_search" then
		cfg.search_range = next_choice(cfg.search_range, { 12, 18, 24, 32, 40 })
	elseif item_id == "cycle_loose" then
		cfg.loose_range = next_choice(cfg.loose_range, { 4, 8, 12, 16, 20 })
	elseif item_id == "cycle_vault" then
		cfg.vault_range = next_choice(cfg.vault_range, { 8, 12, 18, 24, 30 })
	elseif item_id == "cycle_hostile" then
		cfg.hostile_range = next_choice(cfg.hostile_range, { 8, 12, 18, 24, 30 })
	elseif item_id == "cycle_stow" then
		cfg.stow_range = next_choice(cfg.stow_range, { 3, 4.5, 6, 9, 12 })
	elseif item_id == "cycle_timeout" then
		cfg.job_timeout = next_choice(cfg.job_timeout, { 8, 12, 18, 24, 30 })
	elseif item_id == "cycle_mode" then
		vise.storage.set("loot_task_mode", (loot_mode() + 1) % 3)
		menu_dirty = true
		return
	elseif item_id == "hud_right" then
		hud_follow_right = true
	elseif item_id == "reset" then
		reset_config()
		return
	else
		return
	end
	save_config()
end

local function poll_menu()
	if vise.menu == nil or vise.menu.poll_cmd == nil then
		return
	end
	local raw = vise.menu.poll_cmd()
	if type(raw) ~= "string" or raw == "" or raw == menu_last_raw then
		return
	end
	menu_last_raw = raw
	apply_menu_command(raw)
end

if vise.menu ~= nil and vise.menu.poll_cmd ~= nil then
	local previous = vise.menu.poll_cmd()
	if type(previous) == "string" then
		menu_last_raw = previous
	end
end

local function tick_body(dt: number)
	if not logged_first_tick then
		logged_first_tick = true
		if vise.native.available() then
			vise.log("Robbery Partner: tick active (live natives enabled)")
		else
			vise.log("Robbery Partner: tick active (offline mode, natives unavailable)")
		end
		ensure_icons()
		if not vise.ui.available() and not overlay_logged then
			overlay_logged = true
			vise.log("Robbery Partner: overlay is off; set enable_overlay = true in vise.ini for the HUD")
		end
	end

	poll_menu()
	sync_menu()

	if vise.input.just_pressed(PAUSE_KEY) then
		cfg.enabled = not cfg.enabled
		vise.storage.set("enabled", cfg.enabled)
		menu_dirty = true
		vise.log(if cfg.enabled then "Robbery Partner: resumed" else "Robbery Partner: paused")
	end
	if vise.input.just_pressed(HUD_KEY) then
		cfg.show_hud = not cfg.show_hud
		vise.storage.set("show_hud", cfg.show_hud)
		menu_dirty = true
	end

	if not vise.native.available() then
		if not logged_offline then
			logged_offline = true
		end
		state = "idle"
		hud_state = state
		hud_icon = "idle"
		hud_detail = "offline"
		report_status("offline", dt)
		return
	end

	detect_vault_mod()

	local ok_player, player = native("PLAYER::PLAYER_PED_ID", "->h")
	local ok_partner, partner = native("PLAYER::_GET_PARTNER_PED", "->h")
	if not ok_player or not ok_partner or not exists(player) or not exists(partner) then
		state = "idle"
		hud_state = state
		hud_icon = "idle"
		hud_detail = "no partner"
		report_status("no partner", dt)
		return
	end

	local player_health = read_health(player)
	local partner_health = read_health(partner)
	if player_health ~= nil and last_player_health ~= nil and player_health < last_player_health then
		hurt_left = 2.0
	end
	if partner_health ~= nil and last_partner_health ~= nil and partner_health < last_partner_health then
		hurt_left = 2.0
	end
	if player_health ~= nil then
		last_player_health = player_health
	end
	if partner_health ~= nil then
		last_partner_health = partner_health
	end
	if hurt_left > 0 then
		hurt_left -= dt
	end

	if not cfg.enabled then
		state = "paused"
		hud_state = state
		hud_icon = "paused"
		hud_detail = "paused  F8 resumes"
		clear_our_task(partner)
		report_status("paused", dt)
		return
	end

	local threat_reason, threat_detail = threatened(player, partner)
	if threat_reason ~= nil then
		state = "yielding"
		hud_state = state
		hud_icon = "yielding"
		hud_detail = "yielded: " .. threat_reason
		clear_our_task(partner)
		report_status("yielding: " .. threat_reason .. "; " .. threat_detail, dt)
		return
	end

	if our_task then
		job_age += dt
		if job_age >= JOB_TIMEOUT then
			finish_job()
		else
			refresh_job(partner)
		end
	end

	discovery_logged_this_tick = false
	activate_logged_this_tick = false
	table.clear(started_handles)
	scan_age += dt
	local full_scan = not scanned_once or scan_age >= SCAN_IDLE
	if full_scan then
		scan_age = 0
		scanned_once = true
	end
	local px, py, pz = coords(player)
	if px ~= nil and py ~= nil and pz ~= nil then
		discover(player, px, py, pz, full_scan)
		if claimed_by_player ~= nil and not player_using(claimed_by_player, player) then
			local cx, cy, cz = coords(claimed_by_player)
			if cx == nil or cy == nil or cz == nil or distance(px, py, pz, cx, cy, cz) > PLAYER_CLAIM_RANGE then
				claimed_by_player = nil
			end
		end
	end

	if help_stow(player, partner) then
		report_status(hud_state .. ": " .. hud_detail, dt)
		return
	end

	if px ~= nil and py ~= nil and pz ~= nil and help_vault(player, partner, px, py, pz) then
		report_status(hud_state .. ": " .. hud_detail, dt)
		return
	end

	if px ~= nil and py ~= nil and pz ~= nil and help_van(player, partner, px, py, pz) then
		report_status(hud_state .. ": " .. hud_detail, dt)
		return
	end

	local swapped = false
	if not our_task then
		swapped = mirror_weapon(player, partner)
	end
	if not swapped then
		help_jobs(player, partner)
	end
	if not our_task and not swapped then
		state = "idle"
		hud_state = state
		hud_icon = "idle"
		if hud_detail == "loot" or hud_detail == "" then
			hud_detail = "watching"
		end
	end
	report_status(hud_state .. ": " .. hud_detail, dt)
end

vise.on_tick(function(dt: number)
	local ok, err = pcall(tick_body, dt)
	if not ok then
		local message = tostring(err)
		state = "idle"
		hud_state = state
		hud_icon = "idle"
		hud_detail = "tick error"
		if last_status ~= "tick error: " .. message then
			vise.log("Robbery Partner: tick error " .. message)
		end
		report_status("tick error: " .. message, dt)
	end
end)

vise.ui.on_menu(function()
	local menu_x, menu_y = menu_window_origin()
	vise.ui.window("Robbery Partner", function()
		vise.ui.text("State: " .. hud_state)
		vise.ui.text(hud_detail)
		vise.ui.text(if vault_mod then "Vault mod: detected" else "Vault mod: not loaded")
		vise.ui.separator()

		local enabled, enabled_changed = vise.ui.checkbox("Help with robberies", cfg.enabled)
		local hud_on, hud_changed = vise.ui.checkbox("Show HUD", cfg.show_hud)
		local weapons, weapons_changed = vise.ui.checkbox("Mirror weapon wheel", cfg.mirror_weapons)
		local cash, cash_changed = vise.ui.checkbox("Loose cash", cfg.loose_cash)
		local drugs, drugs_changed = vise.ui.checkbox("Loose drugs", cfg.loose_drugs)
		local bags, bags_changed = vise.ui.checkbox("Loose carry bags", cfg.loose_bags)
		local security, security_changed = vise.ui.checkbox("CCTV, alarms, and safes", cfg.security_help)
		local loot, loot_changed = vise.ui.checkbox("Cases, jewelry, tills, gun cases", cfg.loot_help)
		local stow, stow_changed = vise.ui.checkbox("Stow bags in the vehicle", cfg.stow_help)
		local vault, vault_changed = vise.ui.checkbox("Vault sticky help", cfg.vault_help)
		if enabled_changed or hud_changed or weapons_changed or cash_changed or drugs_changed or bags_changed or security_changed or loot_changed or stow_changed or vault_changed then
			cfg.enabled = enabled
			cfg.show_hud = hud_on
			cfg.mirror_weapons = weapons
			cfg.loose_cash = cash
			cfg.loose_drugs = drugs
			cfg.loose_bags = bags
			cfg.security_help = security
			cfg.loot_help = loot
			cfg.stow_help = stow
			cfg.vault_help = vault
			save_config()
		end

		vise.ui.separator()
		local search, search_changed = vise.ui.slider_float("Search range", cfg.search_range, 6.0, 40.0)
		local loose, loose_changed = vise.ui.slider_float("Loose pickup range", cfg.loose_range, 3.0, 20.0)
		local vault_range, vault_range_changed = vise.ui.slider_float("Vault range", cfg.vault_range, 4.0, 30.0)
		local hostile, hostile_changed = vise.ui.slider_float("Hostile range", cfg.hostile_range, 4.0, 30.0)
		local stow_range, stow_range_changed = vise.ui.slider_float("Stow range", cfg.stow_range, 2.0, 12.0)
		local timeout, timeout_changed = vise.ui.slider_float("Job timeout", cfg.job_timeout, 4.0, 30.0)
		local mode = loot_mode()
		local next_mode, mode_changed = vise.ui.slider_int("Loot task mode", mode, 0, 2)
		if search_changed or loose_changed or vault_range_changed or hostile_changed or stow_range_changed or timeout_changed then
			cfg.search_range = search
			cfg.loose_range = loose
			cfg.vault_range = vault_range
			cfg.hostile_range = hostile
			cfg.stow_range = stow_range
			cfg.job_timeout = timeout
			save_config()
		end
		if mode_changed then
			vise.storage.set("loot_task_mode", next_mode)
		end

		vise.ui.separator()
		local shown_x, shown_y = hud_origin()
		local hud_x, hud_x_changed = vise.ui.slider_int("HUD X", math.floor(shown_x + 0.5), 0, 4000)
		local hud_y, hud_y_changed = vise.ui.slider_int("HUD Y", math.floor(shown_y + 0.5), 0, 2400)
		if hud_x_changed or hud_y_changed then
			cfg.hud_x = hud_x
			cfg.hud_y = hud_y
			hud_follow_right = false
			save_config()
		end
		if vise.ui.button("Place HUD on the right") then
			hud_follow_right = true
			save_config()
		end
		if vise.ui.button("Reset settings") then
			reset_config()
		end
		vise.ui.text("Insert opens VISE. Robbery Partner is under Extensions.")
		vise.ui.text("F8 pauses. F7 hides the HUD. Combat still cancels help.")
	end, {
		x = menu_x,
		y = menu_y,
		w = MENU_W,
		h = MENU_H,
		bg = { 0.08, 0.06, 0.14, 0.92 },
	})
end)

vise.ui.on_hud(function()
	if not cfg.show_hud then
		return
	end
	local x, y = hud_origin()
	local drew_gradient = vise.ui.draw_rect_gradient(x, y, HUD_W, HUD_H, 0.10, 0.06, 0.16, 0.92, 0.18, 0.08, 0.22, 0.78, 0)
	if not drew_gradient then
		vise.ui.draw_rect(x, y, HUD_W, HUD_H, 0.08, 0.06, 0.14, 0.88, 8.0)
	end
	vise.ui.draw_rect_outline(x, y, HUD_W, HUD_H, 0.98, 0.62, 0.86, 0.55, 8.0, 1.5)
	local icon = icon_canvases[hud_icon]
	if icon ~= nil then
		vise.ui.canvas_draw(icon, x + 10, y + 13, 32, 32)
	else
		draw_fallback_icon(x + 12, y + 15, hud_icon)
	end
	local title_drawn = vise.ui.draw_text_px(x + 50, y + 8, "Robbery Partner  " .. hud_state, 16, 0.98, 0.62, 0.86, 1.0, 1, 0)
	if not title_drawn then
		vise.ui.draw_text(x + 50, y + 10, "Robbery Partner  " .. hud_state, 0.98, 0.62, 0.86, 1.0)
	end
	local detail_drawn = vise.ui.draw_text_px(x + 50, y + 30, hud_detail, 14, 0.94, 0.96, 1.00, 1.0, 0, 0)
	if not detail_drawn then
		vise.ui.draw_text(x + 50, y + 32, hud_detail, 0.94, 0.96, 1.00, 1.0)
	end
end)
