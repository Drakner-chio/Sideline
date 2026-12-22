local _, ns = ...

-- The group, through Syncline's interface (SynclineAPI, Syncline 0.22+).
-- Without Syncline Sideline works alone. Messages (payload after Syncline's
-- A^2^Sideline^):
--   s^<proto>^<gap kind or ->^<missing XP>^<target level>^<blocked>^<skipped>   my status
--   n^<proto>^<ids>      quests I could take nearby (for group fillers)
--   c^<proto>^<ids>      my catch-up list (missing prerequisites, skipped quests)
--   w^<proto>^<ids>      quests in my log and coming guides (bag check: who needs an item)
--   m^<proto>^<item ids> items on my wish list I still miss (Wish.lua)
--   p^<proto>^f|c^<name>^<ids>^<travel>  I started this mini guide (f: fillers, c: catch-up):
--                         travel: "2>F58-30,T3;2<F30-58" (before accept / before turn-in of pick 2)
--                         everyone builds the same guide under the same name,
--                         not loaded – Syncline loads the leader's guide for all.
-- ids are comma separated and cut to fit one message.
local Group = {}
ns.Group = Group

-- bump with GuideBuilder.FORMAT: clients that build other guides do not mix
local PROTO = 10
local NAME = "Sideline"
local peers = {}        -- [bare name] = { gap, missing, target, blocked, skipped, near = set, catchup = list, wants = set, t }
local api
local lastSent = {}
local lastPlan          -- my last "p" payload, sent again when someone asks
local warned = {}       -- [bare name] = true: told about their other Sideline version

local function Bare(name) return (tostring(name or ""):gsub("%-.*", "")) end

local function L() return ns.L end

function Group.Api()
    local a = _G.SynclineAPI
    if type(a) == "table" and type(a.VERSION) == "number" and a.VERSION >= 1 then return a end
    return nil
end

function Group.Active() return api ~= nil and ns.Call(api.InGroup) == true end
function Group.IsLeader() return api ~= nil and ns.Call(api.IsLeader) == true end

local function idsString(ids, maxLen)
    local parts, len = {}, 0
    for _, id in ipairs(ids or {}) do
        local s = tostring(id)
        if len + #s + 1 > maxLen then break end
        parts[#parts + 1] = s
        len = len + #s + 1
    end
    return table.concat(parts, ",")
end

local function parseIds(text)
    local out = {}
    for id in tostring(text or ""):gmatch("%d+") do out[#out + 1] = tonumber(id) end
    return out
end

local function set(list)
    local s = {}
    for _, id in ipairs(list) do s[id] = true end
    return s
end

-- sends only when the content changed (or force)
local function send(slot, payload, force)
    if not (api and Group.Active()) then return end
    if not force and lastSent[slot] == payload then return end
    if ns.Call(api.Send, NAME, payload, slot) then lastSent[slot] = payload end
end

local function room(prefixLen)
    local max = ns.Call(api.MaxPayload, NAME) or 200
    return max - prefixLen
end

---------------------------------------------------------------------------
-- what I tell the group
---------------------------------------------------------------------------
function Group.Publish(force)
    if not (api and Group.Active()) then return end
    local st, check = ns.state or {}, ns.check or {}
    local gap = st.gap
    local blocked = check.result and #check.result.blocked or 0
    local skipped = check.result and #check.result.skipped or 0
    send("s", table.concat({ "s", PROTO, gap and gap.kind or "-", gap and gap.missing or 0,
        gap and gap.targetLevel or 0, blocked, skipped, ns.version }, "^"), force)

    local near = {}
    for _, c in ipairs(st.ranked or {}) do near[#near + 1] = c.questId end
    send("n", "n^" .. PROTO .. "^" .. idsString(near, room(8)), force)
    send("c", "c^" .. PROTO .. "^" .. idsString(check.list or {}, room(8)), force)

    -- quests I still need: in my log first, then the coming guide steps
    local wants = {}
    local cql = _G.C_QuestLog
    local n = ns.Num(cql and ns.Call(cql.GetNumQuestLogEntries)) or 0
    for i = 1, n do
        local info = ns.Call(cql.GetInfo, i)
        local id = type(info) == "table" and not ns.IsTrue(info.isHeader) and ns.Num(info.questID)
        if id and id > 0 then wants[#wants + 1] = id end
    end
    send("w", "w^" .. PROTO .. "^" .. idsString(wants, room(8)), force)
    -- the quests my guide takes next, and whether I can take them (Share.lua)
    send("e", "e^" .. PROTO .. "^" .. ns.Share.Encode(ns.Share.Upcoming()), force)
    -- my next steps by line, and the ones only I have (Extra.lua)
    Group.PublishWish(force)
    local mine = ns.Extra.Mine()
    send("l", "l^" .. PROTO .. "^" .. ns.Extra.EncodeLines(mine), force)
    Group.SendExtras(mine, force)
end

-- my wish list, the items I still miss
function Group.PublishWish(force)
    if not (api and Group.Active()) then return end
    send("m", "m^" .. PROTO .. "^" .. idsString(ns.Wish.Missing(), room(8)), force)
end

---------------------------------------------------------------------------
-- steps only some of us have (class/race steps, Extra.lua)
---------------------------------------------------------------------------
local myExtras = {}
local toldExtra = {}

local function classOf(name)
    local _, file = ns.Call(_G.UnitClass, name)
    local loc = ns.Call(_G.UnitClass, name)
    return ns.Plain(loc), ns.Plain(file)
end

function Group.SendExtras(mine, force)
    mine = mine or ns.Extra.Mine()
    local lines = {}
    for who, p in pairs(peers) do if p.lines then lines[who] = { lines = p.lines } end end
    myExtras = ns.Extra.Compute(mine, lines)
    -- tell me once: a step coming up that the others don't have
    if ns.Opt("extraWarn") then
        for _, e in ipairs(myExtras) do
            local key = "me:" .. e.line
            if not toldExtra[key] then
                toldExtra[key] = true
                ns.Print(string.format(L().EXTRA_MINE_CHAT, e.index, e.label, table.concat(e.missing, ", ")))
            end
        end
    end
    send("x", "x^" .. PROTO .. "^" .. ns.Extra.EncodeMine(myExtras), force)
end

function Group.MyExtras() return myExtras end

---------------------------------------------------------------------------
-- what the group tells me
---------------------------------------------------------------------------
function Group.OnMessage(sender, payload)
    local f = {}
    for field in (tostring(payload) .. "^"):gmatch("(.-)%^") do f[#f + 1] = field end
    local who = Bare(sender)
    if tonumber(f[2]) ~= PROTO then
        -- another Sideline version: its guides don't match ours, say so once
        if tonumber(f[2]) and not warned[who] then
            warned[who] = true
            ns.Print(string.format(L().OTHER_VERSION, who, tonumber(f[2]) < PROTO and L().OLDER or L().NEWER))
        end
        return
    end
    local p = peers[who] or {}
    peers[who] = p
    local kind = f[1]
    if kind == "s" then
        p.gap = f[3] ~= "-" and f[3] or nil
        p.missing, p.target = tonumber(f[4]) or 0, tonumber(f[5]) or 0
        p.blocked, p.skipped = tonumber(f[6]) or 0, tonumber(f[7]) or 0
        p.version = f[8] ~= "" and f[8] or nil
    elseif kind == "n" then
        p.near = set(parseIds(f[3]))
    elseif kind == "c" then
        p.catchup = parseIds(f[3])
    elseif kind == "w" then
        p.wants = set(parseIds(f[3]))
    elseif kind == "m" then
        p.wish = set(parseIds(f[3]))
    elseif kind == "e" then
        p.share = ns.Share.Decode(f[3])
    elseif kind == "l" then
        p.lines = ns.Extra.DecodeLines(f[3], f[4])
        Group.SendExtras()
    elseif kind == "x" then
        p.extras = ns.Extra.DecodeTheirs(f[3])
        if ns.Opt("extraWarn") then
            for _, e in ipairs(p.extras) do
                local key = who .. ":" .. e.index .. ":" .. e.label
                if not toldExtra[key] then
                    toldExtra[key] = true
                    local cls = classOf(who)
                    ns.Print(string.format(L().EXTRA_THEIRS_CHAT, who .. (cls and (" (" .. cls .. ")") or ""), e.label))
                end
            end
        end
    elseif kind == "p" then
        Group.OnPlan(sender, f[3], f[4], parseIds(f[5]), f[6])
        return
    end
    if api then ns.Call(api.Changed) end
    if ns.UI.IsShown() then ns.UI.Render() end
end

function Group.Peers() return peers end

-- members (with Sideline) who still need a quest: for the bag check
function Group.Wants(questId)
    local out = {}
    for who, p in pairs(peers) do
        if p.wants and p.wants[questId] then out[#out + 1] = who end
    end
    table.sort(out)
    return #out > 0 and out or nil
end

---------------------------------------------------------------------------
-- plans for the whole group
---------------------------------------------------------------------------
-- fillers every Sideline member has nearby (members without Sideline don't count)
function Group.CommonNear()
    local common
    for _, p in pairs(peers) do
        if p.near then
            if not common then
                common = {}
                for id in pairs(p.near) do common[id] = true end
            else
                for id in pairs(common) do if not p.near[id] then common[id] = nil end end
            end
        end
    end
    return common
end

-- XP the group still needs: the largest gap of anyone
function Group.Missing()
    local missing = ns.state and ns.state.gap and ns.state.gap.missing or 0
    for _, p in pairs(peers) do
        if p.gap and p.missing > missing then missing = p.missing end
    end
    return missing > 0 and missing or nil
end

-- everyone's catch-up quests, mine first, without duplicates
function Group.CatchUpUnion()
    local out, seen = {}, {}
    local function add(list)
        for _, id in ipairs(list or {}) do
            if not seen[id] then seen[id] = true; out[#out + 1] = id end
        end
    end
    add(ns.check and ns.check.list)
    local names = {}
    for who in pairs(peers) do names[#names + 1] = who end
    table.sort(names)
    for _, who in ipairs(names) do add(peers[who].catchup) end
    return out
end

function Group.PlanFillers()
    local common = Group.CommonNear()
    local state = ns.Compute(common)
    local picks = state.picks or {}
    -- cover the largest gap in the group
    local missing = Group.Missing()
    if missing and state.ranked then
        picks = ns.Planner.Pick(state.ranked, missing, ns.PlannerOpts())
        picks = ns.Planner.Order(picks, ns.Geo.Player())
    end
    return picks, state
end

local function planRoom()
    return (ns.Call(api.MaxPayload, NAME) or 200) - 4 - 2 - 2 - 18 - 2 - 1
end

-- Do these ids and travel fit into one plan message?
function Group.Fits(ids, travel)
    if not api then return true end
    local n = #(travel or "")
    for _, id in ipairs(ids) do n = n + #tostring(id) + 1 end
    return n <= planRoom()
end

-- The quests that fit into one plan message (the guide is built from exactly these).
function Group.Fit(picks)
    if not api then return picks end
    local room = planRoom() - 24   -- the route's start ("@1434:30.52:22.10;")
    local out, len = {}, 0
    for _, p in ipairs(picks) do
        local n = #tostring(p.questId) + 1
        if len + n > room then break end
        out[#out + 1] = p
        len = len + n
    end
    return out
end

-- Before I load a mini guide: tell the group which one (ns.StartGuide).
function Group.Announce(kind, name, ids, travel)
    if not (api and Group.Active()) then return end
    local list = {}
    for i, id in ipairs(ids) do list[i] = tostring(id) end
    lastPlan = table.concat({ "p", PROTO, kind == "catchup" and "c" or "f", name, table.concat(list, ","), travel or "" }, "^")
    send("p", lastPlan, true)
end

-- leader, for everyone: fillers all have nearby / everyone's catch-up quests
function Group.StartFillers()
    if not Group.IsLeader() then return end
    local picks, state = Group.PlanFillers()
    if #picks == 0 then ns.Print(L().NO_QUESTS); return end
    if ns.StartGuide(picks, "fill", state.main) then ns.UI.Hide() end
end

function Group.StartCatchUp()
    if not Group.IsLeader() then return end
    local ids = Group.CatchUpUnion()
    if #ids == 0 then return end
    if ns.StartGuide(ns.PicksFor(ids), "catchup") then ns.UI.Hide() end
end

-- Someone started a mini guide: prepare the same one here. When it is the
-- leader's, Syncline loads it with everyone's own Syncline setting.
function Group.OnPlan(sender, kind, name, ids, travel)
    if #ids == 0 or type(name) ~= "string" or not name:find("^Sideline [CF]%-%x+$") then return end
    local ready = ns.PrepareGuide(kind == "c" and "catchup" or "fill", name, ids, travel)
    local fromLeader = false
    for _, m in ipairs(ns.Call(api.Members) or {}) do
        if m.lead and Bare(m.name) == Bare(sender) then fromLeader = true end
    end
    if ready and fromLeader then
        ns.Print(string.format(L().PLAN_READY, Bare(sender)))
        -- quests I already turned in: RestedXP skips their steps here by itself
        local cql, done = _G.C_QuestLog, 0
        for _, id in ipairs(ids) do
            if ns.IsTrue(cql and ns.Call(cql.IsQuestFlaggedCompleted, id)) then done = done + 1 end
        end
        if done > 0 then ns.Print(string.format(L().PLAN_DONE_HERE, done, #ids)) end
    end
end

-- my mini guide is still loaded: the plan again for whoever asks (reload, join)
local function resendPlan()
    if not lastPlan then return end
    local name = lastPlan:match("^p%^%d+%^[cf]%^([^%^]+)%^")
    local guide = ns.RXPAdapter.CurrentGuide()
    if guide and guide.name == name then send("p", lastPlan, true) end
end

---------------------------------------------------------------------------
-- Syncline's card and strip
---------------------------------------------------------------------------
local function line(who, p)
    local Lx = L()
    local parts = {}
    if p.gap then parts[#parts + 1] = string.format(Lx.GROUP_GAP, ns.FormatNumber(p.missing)) end
    if (p.blocked or 0) + (p.skipped or 0) > 0 then
        parts[#parts + 1] = string.format(Lx.GROUP_CHECK, (p.blocked or 0) + (p.skipped or 0))
    end
    if #parts == 0 then return nil end
    return who .. ": " .. table.concat(parts, " · ")
end

local function myPeer()
    local st, check = ns.state or {}, ns.check or {}
    return {
        gap = st.gap and st.gap.kind, missing = st.gap and st.gap.missing or 0,
        blocked = check.result and #check.result.blocked or 0,
        skipped = check.result and #check.result.skipped or 0,
    }
end

-- Who has to walk to the next quest givers (Share.lua)
local SHARE_ROWS = 4
local function shareText(id, j, Lx)
    local name = ns.QuestLabel(id)
    local s
    if j.kind == "one" then
        s = "|cff7bd88f" .. Lx.SHARE_ONE .. "|r"
    elseif j.kind == "have" then
        s = "|cff7bd88f" .. string.format(Lx.SHARE_HAVE, table.concat(j.have, ", ")) .. "|r"
    elseif j.shareable == false then
        s = "|cffffb86c" .. string.format(Lx.SHARE_ALL, table.concat(j.need, ", ")) .. "|r"
    else
        -- shareable unknown, or only one still needs it
        s = string.format(Lx.SHARE_GO, table.concat(j.need, ", "))
    end
    local extra = {}
    for _, b in ipairs(j.blocked) do
        local key = ({ p = "SHARE_NEEDS_PRE", l = "SHARE_NEEDS_LEVEL", b = "SHARE_NEEDS_BANK", i = "SHARE_NEEDS_ITEM" })[b[2]]
        extra[#extra + 1] = string.format(Lx[key], b[1])
    end
    if #extra > 0 then s = s .. " |cff9aa0aa· " .. table.concat(extra, " · ") .. "|r" end
    return name .. ": " .. s
end

local LETTER = { o = "SHARE_ST_OK", d = "SHARE_ST_DONE", h = "SHARE_ST_HAVE", l = "SHARE_ST_LEVEL",
                 p = "SHARE_ST_PRE", n = "SHARE_ST_NO", b = "SHARE_ST_BANK", i = "SHARE_ST_ITEM",
                 ["?"] = "SHARE_ST_UNKNOWN" }

function Group.ShareRows(snap)
    local rows, Lx = {}, L()
    local members = snap and snap.members or {}
    if #members < 2 then return rows end
    for _, id in ipairs(ns.Share.Upcoming()) do
        if #rows >= SHARE_ROWS then break end
        local statuses = {}
        for _, m in ipairs(members) do
            local who = Bare(m.name)
            if m.me then statuses[who] = ns.Share.Status(id) or "?"
            else
                local p = peers[who]
                statuses[who] = p and p.share and p.share[id] or "?"
            end
        end
        local j = ns.Share.Judge(id, statuses)
        if j.kind ~= "none" then
            local tip = { ns.QuestLabel(id),
                j.shareable == true and Lx.SHARE_TIP_YES or j.shareable == false and Lx.SHARE_TIP_NO or Lx.SHARE_TIP_UNKNOWN }
            local names = {}
            for n in pairs(statuses) do names[#names + 1] = n end
            table.sort(names)
            for _, n in ipairs(names) do tip[#tip + 1] = n .. ": " .. Lx[LETTER[statuses[n]] or "SHARE_ST_UNKNOWN"] end
            rows[#rows + 1] = { text = shareText(id, j, Lx), tip = tip, onClick = function() ns.Refresh(true) end }
        end
    end
    return rows
end

-- who has steps the others don't (at most 4 lines)
function Group.ExtraRows(snap)
    local rows, Lx = {}, L()
    local members = snap and snap.members or {}
    if #members < 2 then return rows end
    for i, e in ipairs(myExtras) do
        if i > 2 then break end
        rows[#rows + 1] = {
            text = "|cffffb86c" .. Lx.EXTRA_MINE .. "|r " .. string.format(Lx.EXTRA_STEP, e.index, e.label),
            tip = { Lx.EXTRA_TIP, string.format(Lx.EXTRA_NOT_AT, table.concat(e.missing, ", ")) },
        }
    end
    for _, m in ipairs(members) do
        local who = Bare(m.name)
        local p = not m.me and peers[who]
        if p and p.extras and #p.extras > 0 and #rows < 4 then
            local cls = classOf(m.name)
            local e = p.extras[1]
            local more = #p.extras > 1 and (" +" .. (#p.extras - 1)) or ""
            local tip = { Lx.EXTRA_TIP }
            for _, x in ipairs(p.extras) do tip[#tip + 1] = string.format(Lx.EXTRA_STEP, x.index, x.label) end
            rows[#rows + 1] = {
                text = "|cffffb86c" .. who .. (cls and (" (" .. cls .. ")") or "") .. "|r " .. string.format(Lx.EXTRA_THEIRS, e.label) .. more,
                tip = tip,
            }
        end
    end
    return rows
end

function Group.Rows(snap)
    local rows = {}
    local Lx = L()
    for _, m in ipairs(snap and snap.members or {}) do
        local who = Bare(m.name)
        local p = m.me and myPeer() or peers[who]
        local text = p and line(who, p)
        if text then
            rows[#rows + 1] = { text = text, tip = { Lx.TITLE, Lx.GROUP_TIP }, onClick = function() ns.Refresh(true) end }
        end
    end
    for _, r in ipairs(Group.ExtraRows(snap)) do rows[#rows + 1] = r end
    for _, r in ipairs(Group.ShareRows(snap)) do rows[#rows + 1] = r end
    if snap and snap.isLeader then
        if Group.Missing() then
            rows[#rows + 1] = { text = "|cff4fc3f7" .. Lx.GROUP_START_FILL .. "|r",
                tip = { Lx.GROUP_START_FILL, Lx.GROUP_START_FILL_TIP }, onClick = Group.StartFillers }
        end
        if #Group.CatchUpUnion() > 0 then
            rows[#rows + 1] = { text = "|cff4fc3f7" .. Lx.GROUP_START_CATCHUP .. "|r",
                tip = { Lx.GROUP_START_CATCHUP, Lx.GROUP_START_CATCHUP_TIP }, onClick = Group.StartCatchUp }
        end
    end
    return rows
end

function Group.DockLines(snap)
    local out = {}
    local Lx = L()
    local st = ns.state or {}
    local gaps = 0
    for _, p in pairs(peers) do if p.gap then gaps = gaps + 1 end end
    if st.gap then gaps = gaps + 1 end
    if gaps > 0 then
        out[#out + 1] = { text = "|cff4fc3f7Sideline|r: " .. string.format(Lx.DOCK_GAPS, gaps),
            tip = Lx.GROUP_TIP, onClick = function() ns.Refresh(true) end }
    end
    return out
end

function Group.Init()
    api = Group.Api()
    if not api then return end
    ns.Call(api.Register, NAME, {
        title = ns.L.GROUP_CARD,
        onMessage = Group.OnMessage,
        onRequest = function() Group.Publish(true); resendPlan() end,
        rows = Group.Rows,
        dock = Group.DockLines,
        views = { full = true, quests = true, compact = true },
    })
end

-- tests
function Group._Reset() peers, lastSent, lastPlan, api = {}, {}, nil, nil end
