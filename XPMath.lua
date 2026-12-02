local _, ns = ...

local XP = {}
ns.XP = XP

-- XP needed to finish each level (Classic Era values). Forever may differ, so
-- values seen in game (UnitXPMax) are stored in SidelineDB.xpMax and win.
XP.classic = {
    400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600,
    8800, 10100, 11400, 12900, 14400, 16000, 17700, 19400, 21300, 23200,
    25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
    50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700,
    95800, 101000, 106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500,
    153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800,
}

-- learned: optional table level -> xpMax seen in game
function XP.MaxFor(level, learned)
    if learned and type(learned[level]) == "number" and learned[level] > 0 then
        return learned[level]
    end
    return XP.classic[level]
end

-- Turns an RestedXP `.xp` element ({level=, xp=}) into a target:
-- target level and XP into that level.
--   .xp 7       -> level 7, 0 XP
--   .xp 4-610   -> level 3 with (max(3) - 610) XP
--   .xp 7+3520  -> level 7, 3520 XP
--   .xp 7.5     -> level 7, 50 % of max(7)
-- maxFor(level) returns the XP needed for that level.
function XP.TargetFromElement(level, xp, maxFor)
    if type(level) ~= "number" then return nil end
    xp = type(xp) == "number" and xp or 0
    if xp < 0 then
        local lvl = level - 1
        local max = maxFor(lvl)
        if not max then return nil end
        return lvl, math.max(0, max + xp)
    elseif xp >= 1 then
        return level, xp
    elseif xp > 0 then
        local max = maxFor(level)
        if not max then return nil end
        return level, math.floor(max * xp)
    end
    return level, 0
end

-- XP still missing from (level, curXP) to (targetLevel, targetXP).
-- curMax is UnitXPMax for the current level; maxFor(level) for later levels.
function XP.Missing(level, curXP, curMax, targetLevel, targetXP, maxFor)
    if not (level and curXP and targetLevel and targetXP) then return nil end
    if level > targetLevel then return 0 end
    if level == targetLevel then
        return math.max(0, targetXP - curXP)
    end
    local total = math.max(0, (curMax or maxFor(level) or 0) - curXP)
    for l = level + 1, targetLevel - 1 do
        local max = maxFor(l)
        if not max then return nil end
        total = total + max
    end
    return total + targetXP
end

-- XP a quest gives at the player's level. QuestieDB ships the base XP
-- (Support "QuestXP": {questLevel, xp}); the reduction for lower quests is
-- applied here. On Forever: full XP down to 5 levels below, then 80 % / 60 % / 50 %.
function XP.QuestReward(baseXP, questLevel, playerLevel, maxLevel)
    if not (baseXP and questLevel and playerLevel) or baseXP <= 0 or questLevel <= 0 then return 0 end
    if maxLevel and playerLevel >= maxLevel then return 0 end
    local factor = 2 * (questLevel - playerLevel) + 20
    if factor < 5 then factor = 5 elseif factor > 10 then factor = 10 end
    local xp = baseXP * factor / 10
    -- the game rounds rewards to steps of 5/10/25/50
    if xp <= 100 then
        xp = 5 * math.floor((xp + 2) / 5)
    elseif xp <= 500 then
        xp = 10 * math.floor((xp + 5) / 10)
    elseif xp <= 1000 then
        xp = 25 * math.floor((xp + 12) / 25)
    else
        xp = 50 * math.floor((xp + 25) / 50)
    end
    return xp
end

-- Quest colour rule: red at +5 levels, orange at +3/+4.
XP.TOO_HIGH = 3

-- Level the player should reach before a quest of questLevel is comfortable.
function XP.ComfortLevel(questLevel)
    return questLevel - XP.TOO_HIGH + 1
end
