-- Keep Outfit 0.1.0: the story save itself remembers what Lucia and Jason wear, and a load puts it back.
-- Uses VISE's story save blobs, so an older save brings back the outfit of that save, never a newer one.
local VERSION = "0.3.0"
local NAME = "Keep Outfit"
local LEADS = { [0xD058819F] = "Lucia", [0x072B3FF4] = "Jason" }
local NO_PIECE = "0x0000000000000000"
local LOOK_S = 1.0 -- seconds between two looks at what is worn
-- After a load the game and other mods dress her first: not before MIN_S, and only once nothing has changed for STILL_S.
local MIN_S, STILL_S, MAX_S = 8.0, 4.0, 30.0
local HELD_S = 5.0 -- so long the saved outfit must stay on before it counts as back
local LOAD_S = 6.0 -- seconds the game may take to load the clothes
local TRIES = 3

-- The outfit she comes back to (after a mission). The game may only be pointed at its ten saved outfits or at this
-- slot; anything else makes it dress her again and again.
local LASTING = 0x9D26590D
-- Workout Wear, Swimwear, Bathrobe, Underwear, Nightwear while the game has her in one for a while.
local FOR_A_WHILE = { [0x41E5E6B6] = true, [0x44A72B72] = true, [0xE2C176D8] = true, [0x89DB5AEC] = true, [0x1116FCCB] = true }
local CALM_S = 5.0 -- unchanged this long before it counts
local AFTER_MISSION_S = 30.0 -- the game still has to dress her back

-- The places of clothes (GARMENTS) and of the things worn with them. Body, face and hair are never touched.
local GARMENTS = {
	0xB7174333, 0x3F50F104, 0x1B3E549C, 0x70D4BE6A, 0xB82D0DBA, 0xAC641C9A, 0x690FFEE0, 0x96B79275,
	0xE067789F, 0xAC82AD6B, 0xA2926F9B, 0x80247D56, 0xA90AE93C, 0xBCFEAD6C, 0xF2A85059, 0xE06D30CE,
	0x485EE834, 0x1F46FAEE, 0x1D4C528A, 0x917311A8, 0xA0E3AB7F, 0xD7C6BADD, 0x777EC6EF, 0x7B420F92,
	0xA997270C, 0x34596CE1, 0xB26E035D, 0x1FA32872, 0x768BC00A, 0x4E347DC1,
}
local EXTRAS = {
	0x284F1925, 0xE42FA6F7, 0x7FE84E9E, 0xD49A5421, 0xB8F8D0AE, 0x7939AA29, 0xB4489362, 0x9925C067,
	0x2A22B906, 0xA6D134C6, 0xEABE0032, 0xBCC9A791, 0x45A97776, 0xB2ADC02D, 0xA6AD4665, 0xAA762282,
	0x05CB9F45, 0x7505EF42, 0xBF718B3A, 0x6BC93976, 0xC612EE21, 0x5FC29285,
}
local KIND: { [number]: number } = {} -- place -> 2 a garment, 1 something else worn
for _, k in EXTRAS do
	KIND[k] = 1
end
for _, k in GARMENTS do
	KIND[k] = 2
end

local Keep = {}
Keep.hooks = {} :: any -- tests: native, get, set, log

local function log(text: string)
	if Keep.hooks.log then
		Keep.hooks.log(text)
	else
		vise.log("keep_outfit: " .. text)
	end
end

local function call(name: string, sig: string, ...: any): any
	local ok, v = pcall(Keep.hooks.native or vise.native.call :: any, name, sig, ...)
	if ok then
		return v
	end
	log(name .. " failed: " .. string.sub(tostring(v), 1, 150))
	return nil
end

local function save_get(): (number?, string?, string?)
	local ok, gen, payload, why = pcall(Keep.hooks.get or function(n)
		return (vise :: any).gameui.save_get(n)
	end, NAME)
	if ok and type(gen) == "number" then
		return gen, payload, why
	end
	return nil, nil, nil
end

local function save_set(gen: number, payload: string)
	local ok, err = pcall(Keep.hooks.set or function(n, g, p)
		(vise :: any).gameui.save_set(n, g, p)
	end, NAME, gen, payload)
	if not ok then
		log("save_set failed: " .. string.sub(tostring(err), 1, 150))
	end
end

local function new_list(): number?
	local c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	return if type(c) == "number" and c % 65536 ~= 65535 then c else nil
end

local function let_go(list: number)
	call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", list)
end

local places: { [string]: number } = {}

local function kind(piece: string): number
	local k = places[piece]
	if not k then
		local slot = call("MISC::_GET_KIT_CATEGORY", "u32->u32", tonumber(string.sub(piece, -8), 16))
		k = if type(slot) == "number" then KIND[slot] or 0 else 0
		places[piece] = k
	end
	return k
end

-- What the ped wears, as a new list, its clothing and whether any of that is a garment. The caller releases the list.
local function worn(ped: any): (number?, { string }?, boolean)
	local list = new_list()
	if list == nil then
		return nil, nil, false
	end
	if call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, list) ~= true then
		let_go(list)
		return nil, nil, false
	end
	local pieces: { string } = {}
	local dressed, read = false, 0
	for i = 0, 255 do
		local piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", list, i)
		if type(piece) ~= "string" then
			let_go(list)
			return nil, nil, false
		end
		if piece == NO_PIECE then
			break
		end
		read += 1
		local k = kind(piece)
		if k > 0 then
			table.insert(pieces, piece)
			dressed = dressed or k == 2
		end
	end
	if read == 0 then
		let_go(list)
		return nil, nil, false
	end
	table.sort(pieces)
	return list, pieces, dressed
end

-- "1|lead=piece,piece;lead=..."
function Keep.encode(looks: { [number]: { string } }): string
	local parts = {}
	for who, pieces in looks do
		table.insert(parts, string.format("%08X=%s", who, table.concat(pieces, ",")))
	end
	table.sort(parts)
	return "1|" .. table.concat(parts, ";")
end

function Keep.decode(payload: string?): { [number]: { string } }
	local looks: { [number]: { string } } = {}
	local body = payload and string.match(payload, "^1|(.*)$")
	for who, list in string.gmatch(body or "", "(%x+)=([^;]+)") do
		looks[tonumber(who, 16) :: number] = string.split(list, ",")
	end
	return looks
end

local gen = -1
local looks: { [number]: { string } } = {} -- what the save will hold
local due: { [number]: { string } } = {} -- still to be put back after the load
local written = ""
local menu = false
local wait = 0.0
local age, still, held, before = 0.0, 0.0, 0.0, "" -- since the load: of the look at her
local tries = 0
type Dress = { list: number, look: any, waited: number, ped: any, who: number }
local dress: Dress? = nil

local function drop_dress()
	if dress then
		let_go(dress.list)
		dress = nil
	end
end

local marked: { [number]: string } = {} -- what she was last told to come back to
local seen, calm, after = "", 0.0, 0.0
local closed, chosen = false, nil :: string? -- a menu was just closed; the look it left her in

local function sync()
	local g, payload, why = save_get()
	if g == nil or g == gen then
		return
	end
	drop_dress()
	gen, looks, due, written, tries = g, Keep.decode(payload), Keep.decode(payload), payload or "", 0
	age, still, held, before = 0.0, 0.0, 0.0, ""
	marked, seen, calm, after, closed, chosen = {}, "", 0.0, 0.0, false, nil
	if next(looks) == nil then
		log(if why == "not_read" then "this save's outfit could not be read" else "this save holds no outfit yet")
	end
end

-- Takes off what the saved look does not have and puts on what it has.
local function start_dress(ped: any, who: number, list: number, have: { string }, want: { string })
	local wanted, had = {}, {}
	for _, p in want do
		wanted[p] = true
	end
	for _, p in have do
		had[p] = true
	end
	local ok = true
	for _, p in have do
		if not wanted[p] then
			local id = tonumber(string.sub(p, -8), 16)
			call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "i32,u32->b", list, id)
		end
	end
	for _, p in want do
		if not had[p] then
			ok = call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", list, p) == true and ok
		end
	end
	if not ok then
		log("some pieces of the saved outfit are not available now")
	end
	if call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", list) == true then
		dress = { list = list, look = nil, waited = 0.0, ped = ped, who = who }
	else
		log("the game did not take the saved outfit")
		let_go(list)
	end
end

local function finish_dress(d: Dress, step: number)
	d.waited += step
	d.look = d.look or call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", d.list)
	if d.look ~= nil and call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", d.look) == true then
		call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", d.ped, d.look, false)
		log(string.format("%s: the saved outfit is put on", LEADS[d.who]))
		wait = 3.0
		drop_dress()
	elseif d.waited >= LOAD_S then
		log("the saved outfit did not load in time")
		drop_dress()
	end
end

local function same(a: { string }, b: { string }): boolean
	return table.concat(a, ",") == table.concat(b, ",")
end

-- Keeps the outfit she comes back to the same as what she wears, outside missions.
local function come_back_to(who: number, list: number, pieces: { string }, dressed: boolean)
	after = math.max(0.0, after - LOOK_S)
	if call("VISE::_IS_MISSION_ACTIVE", "->b") ~= false then
		after, calm = AFTER_MISSION_S, 0.0
		return
	end
	local look = table.concat(pieces, ",")
	if closed then
		closed, chosen = false, look
	end
	if look ~= seen then
		seen, calm = look, 0.0
		return
	end
	calm += LOOK_S
	-- Nothing on counts only if it was chosen in a menu: the shower looks the same.
	if calm < CALM_S or after > 0.0 or look == marked[who] or not (dressed or look == chosen) then
		return
	end
	if FOR_A_WHILE[call("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,u32->u32", who, 0)] then
		return
	end
	if call("MISC::_COPY_OUTFIT_COLLECTION_TO_PERSCHAR_OUTFIT", "u32,i32,u32->b", who, list, LASTING) == true then
		call("PERSCHAR::_SET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,u32,i32->", who, LASTING, 1)
		marked[who] = look
		log(string.format("%s comes back to what is worn now (%d pieces)", LEADS[who], #pieces))
	end
end

function Keep.tick(step: number)
	sync()
	if dress then
		finish_dress(dress, step)
		return
	end
	wait -= step
	if next(due) then
		age, still = age + step, still + step
	end
	if wait > 0.0 or gen < 0 then
		return
	end
	wait = LOOK_S
	-- A menu tries clothes on and takes them off for a while: that is not what she wears. Whoever opens one after a
	-- load is choosing for themselves.
	if menu then
		due = {}
		return
	end
	local ped = call("PLAYER::PLAYER_PED_ID", "->h")
	local who = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
	if ped == nil or type(who) ~= "number" or not LEADS[who] then
		return
	end
	-- Only the lead the save starts with is put right; the other one is dressed by the game at the switch.
	if due[who] then
		due = { [who] = due[who] }
	else
		due = {}
	end
	local list, pieces, dressed = worn(ped)
	if list == nil or pieces == nil then
		return
	end
	local want = due[who]
	if want then
		local now = table.concat(pieces, ",")
		if now ~= before then
			before, still, held = now, 0.0, 0.0
		end
		if same(pieces, want) then
			held += LOOK_S
			if age >= MIN_S and held >= HELD_S then
				log(string.format("%s: wears the saved outfit (%d pieces)", LEADS[who], #want))
				due = {}
			end
		elseif (age >= MIN_S and still >= STILL_S) or age >= MAX_S then
			if tries < TRIES then
				tries += 1
				still, held = 0.0, 0.0
				start_dress(ped, who, list, pieces, want)
				return
			end
			log(string.format("%s: still not the saved outfit after %d tries, left as is", LEADS[who], TRIES))
			due = {}
		end
		let_go(list)
		return
	end
	come_back_to(who, list, pieces, dressed)
	let_go(list)
	-- Nothing on is the shower or Make Nude, and vi_body dresses her again after either: the save keeps the clothes.
	if not dressed then
		return
	end
	looks[who] = pieces
	local payload = Keep.encode(looks)
	if payload ~= written then
		written = payload
		save_set(gen, payload)
	end
end

function Keep.on_state(payload: any)
	if type(payload) ~= "table" or type(payload.t) ~= "string" or (tonumber(payload.i) or 1) ~= 1 then
		return
	end
	local text = "\n" .. payload.t
	local was = menu
	menu = string.find(text, "\nopen\t1", 1, true) ~= nil or string.find(text, "\nmode\toutfit", 1, true) ~= nil
	closed = closed or (was and not menu)
end

if not Keep.hooks.native and vise and vise.events and vise.on_tick then
	vise.events.on("racemenu.state", function(payload: any)
		Keep.on_state(payload)
	end)
	vise.on_tick(function(dt: number)
		if not vise.native.available() then
			return
		end
		-- VISE drops a tick that fails until the script is loaded again.
		local ok, err = pcall(Keep.tick, if dt > 0.0 and dt < 0.25 then dt else 1.0 / 60.0)
		if not ok then
			log("error: " .. string.sub(tostring(err), 1, 200))
		end
	end)
	vise.on_unload(function(_: string)
		drop_dress()
	end)
	log("version " .. VERSION .. " loaded")
end

return Keep
