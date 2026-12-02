local _, ns = ...

-- Decides from plain data whether the player can take a quest right now.
-- QuestieDB only ships data; this is Sideline's own, deliberately cautious
-- version of the rules (anything we cannot check is treated as "not available").
local Availability = {}
ns.Availability = Availability

-- Masks can exceed 32 bits, so no bit library: test one power-of-two bit.
function Availability.HasBit(mask, bit)
    if not (mask and bit) or bit <= 0 then return false end
    return math.floor(mask / bit) % 2 == 1
end

local function nonZero(v) return v ~= nil and v ~= 0 end

local function anyIn(list, fn)
    if type(list) ~= "table" then return false end
    for _, id in ipairs(list) do
        if fn(id) then return true end
    end
    return false
end

local function allIn(list, fn)
    if type(list) ~= "table" then return true end
    for _, id in ipairs(list) do
        if not fn(id) then return false end
    end
    return true
end

--[[ q: quest fields as QuestieDB returns them (numbers 0 when unset)
p = {
  level, raceMask, classMask, maxLevelAbove,
  done = function(id) -> bool,     -- completed
  active = function(id) -> bool,   -- in the quest log
}
Returns true or false, reason ]]
function Availability.Check(id, q, p)
    if p.done(id) then return false, "done" end
    if p.active(id) then return false, "active" end

    local questLevel = q.questLevel or 0
    if questLevel <= 0 then return false, "nolevel" end -- event/special quests
    if (q.requiredLevel or 0) > p.level then return false, "minlevel" end
    if nonZero(q.requiredMaxLevel) and q.requiredMaxLevel < p.level then return false, "maxlevel" end
    if questLevel > p.level + (p.maxLevelAbove or 2) then return false, "toohigh" end

    if nonZero(q.requiredRaces) and not Availability.HasBit(q.requiredRaces, p.raceMask) then
        return false, "race"
    end
    if nonZero(q.requiredClasses) and not Availability.HasBit(q.requiredClasses, p.classMask) then
        return false, "class"
    end

    -- repeatable / needs an event
    local special = q.specialFlags or 0
    if Availability.HasBit(special, 1) or Availability.HasBit(special, 2) then return false, "special" end

    -- requirements Sideline does not track: skip those quests
    if q.requiredSkill or q.requiredRanks or q.requiredMinRep or q.requiredMaxRep
        or nonZero(q.requiredSpell) or nonZero(q.requiredSpecialization)
        or q.requiredSourceItems then
        return false, "requirement"
    end

    -- chain position
    if q.preQuestSingle then
        if not anyIn(q.preQuestSingle, p.done) then return false, "prequest" end
    elseif q.preQuestGroup then
        if not allIn(q.preQuestGroup, p.done) then return false, "prequest" end
    end
    if nonZero(q.parentQuest) then return false, "child" end
    if nonZero(q.nextQuestInChain) and (p.done(q.nextQuestInChain) or p.active(q.nextQuestInChain)) then
        return false, "later"
    end
    local doneOrActive = function(x) return p.done(x) or p.active(x) end
    if anyIn(q.exclusiveTo, doneOrActive) then return false, "exclusive" end
    if nonZero(q.breadcrumbForQuestId) then return false, "breadcrumb" end
    if nonZero(q.disabledByQuest) and p.active(q.disabledByQuest) then return false, "disabled" end
    if nonZero(q.availableUntilCompleted) and p.done(q.availableUntilCompleted) then return false, "expired" end
    if nonZero(q.availableStartingWith) and not doneOrActive(q.availableStartingWith) then
        return false, "notyet"
    end
    return true
end

-- Could this character ever take the quest (race, class, not repeatable,
-- nothing untracked)? Used for catch-up lists, where prerequisites are about
-- to be done. Returns true or false, reason.
function Availability.Eligible(q, p)
    if (q.questLevel or 0) <= 0 then return false, "nolevel" end
    if nonZero(q.requiredRaces) and not Availability.HasBit(q.requiredRaces, p.raceMask) then return false, "race" end
    if nonZero(q.requiredClasses) and not Availability.HasBit(q.requiredClasses, p.classMask) then return false, "class" end
    local special = q.specialFlags or 0
    if Availability.HasBit(special, 1) or Availability.HasBit(special, 2) then return false, "special" end
    if q.requiredSkill or q.requiredRanks or q.requiredMinRep or q.requiredMaxRep
        or nonZero(q.requiredSpell) or nonZero(q.requiredSpecialization) then
        return false, "requirement"
    end
    return true
end

-- Fields Check needs, for one GetAll call.
Availability.FIELDS = {
    "questLevel", "requiredLevel", "requiredMaxLevel", "requiredRaces", "requiredClasses",
    "specialFlags", "requiredSkill", "requiredRanks", "requiredMinRep", "requiredMaxRep",
    "requiredSpell", "requiredSpecialization", "requiredSourceItems",
    "preQuestSingle", "preQuestGroup", "parentQuest", "nextQuestInChain", "exclusiveTo",
    "breadcrumbForQuestId", "disabledByQuest", "availableUntilCompleted", "availableStartingWith",
}
