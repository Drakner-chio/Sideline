local _, ns = ...

local Gap = {}
ns.Gap = Gap

local XP = ns.XP

--[[ Finds a gap from plain data (no game calls here, so it is testable).
ctx = {
  level, xp, xpMax,            -- player
  maxFor = function(level),    -- XP needed per level
  xpElements = { {level=, xp=, reverse=, skipstep=} },  -- `.xp` in the active step
  upcoming = { {questId=, questLevel=} },               -- quests accepted in the next steps
}
Returns nil or { kind = "grind" | "underlevel", missing, targetLevel, targetXP, questId, questLevel }
]]
function Gap.Detect(ctx)
    if not (ctx and ctx.level and ctx.xp) then return nil end
    local maxFor = ctx.maxFor

    -- 1) grind step in the active step
    for _, el in ipairs(ctx.xpElements or {}) do
        -- `<` (reverse) and skip-conditions are not grind instructions
        if not el.reverse and not el.skipstep then
            local tLevel, tXP = XP.TargetFromElement(el.level, el.xp, maxFor)
            if tLevel then
                local missing = XP.Missing(ctx.level, ctx.xp, ctx.xpMax, tLevel, tXP, maxFor)
                if missing and missing > 0 then
                    return { kind = "grind", missing = missing, targetLevel = tLevel, targetXP = tXP }
                end
            end
        end
    end

    -- 2) quest in the next steps that is too high (orange/red)
    for _, q in ipairs(ctx.upcoming or {}) do
        if q.questLevel and q.questLevel - ctx.level >= XP.TOO_HIGH then
            local tLevel = XP.ComfortLevel(q.questLevel)
            local missing = XP.Missing(ctx.level, ctx.xp, ctx.xpMax, tLevel, 0, maxFor)
            if missing and missing > 0 then
                return {
                    kind = "underlevel", missing = missing, targetLevel = tLevel, targetXP = 0,
                    questId = q.questId, questLevel = q.questLevel,
                }
            end
        end
    end
    return nil
end
