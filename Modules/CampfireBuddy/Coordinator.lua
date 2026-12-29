local _, BOT = ...
local CB = BOT.CampfireBuddy

-- Pure-Lua coordination engine (Min-Cost Max-Flow via SPFA).

CB.Coordinator = {}

local function IsStatusEligible(status, includeStash)
    if status == CB.Data.STATUS.READY_BAGS then return true end
    if includeStash and status == CB.Data.STATUS.READY_STASH then return true end
    return false
end

local function CountClassesInRoster(roster)
    local counts = {}
    for _, member in pairs(roster or {}) do
        if member.isOnline ~= false and member.classFile then
            counts[member.classFile] = (counts[member.classFile] or 0) + 1
        end
    end
    return counts
end

local function PickFirePlacer(fireKey, sortedPeerNames, peers, roster, includeStash)
    local best = nil
    for _, name in ipairs(sortedPeerNames) do
        local member = roster[name]
        local cap = peers[name]
        if (not member or member.isOnline ~= false) and cap and cap.campfires and cap.campfires[fireKey] then
            local status = cap.campfires[fireKey].status
            if IsStatusEligible(status, includeStash) then
                local rank = (status == CB.Data.STATUS.READY_BAGS) and 2 or 1
                if not best or rank > best.rank then
                    best = {
                        name = name,
                        status = status,
                        rank = rank,
                        spellName = cap.campfires[fireKey].spellName,
                        useItem = cap.campfires[fireKey].useItem,
                    }
                end
            end
        end
    end
    return best
end

local function ResolveFireAndPlacer(requestedFireSize, sortedPeerNames, peers, roster, includeStash)
    if requestedFireSize == 3 or requestedFireSize == 5 or requestedFireSize == 10 then
        local fireDef = CB.Data.CAMPFIRE_BY_SLOTS[requestedFireSize]
        local placer = PickFirePlacer(fireDef.key, sortedPeerNames, peers, roster, includeStash)
        return fireDef, placer
    end

    for _, cf in ipairs(CB.Data.CAMPFIRES) do
        local placer = PickFirePlacer(cf.key, sortedPeerNames, peers, roster, false)
        if placer then
            return cf, placer
        end
    end
    if includeStash then
        for _, cf in ipairs(CB.Data.CAMPFIRES) do
            local placer = PickFirePlacer(cf.key, sortedPeerNames, peers, roster, true)
            if placer then
                return cf, placer
            end
        end
    end

    return CB.Data.CAMPFIRE_BY_KEY.BASIC, nil
end

local function EvaluateClassCoverage(priorityOrder, classCounts, skipClassBuffs)
    local coverage = {}
    if not skipClassBuffs then
        return coverage
    end

    local paladinBudget = classCounts["PALADIN"] or 0

    for _, famKey in ipairs(priorityOrder) do
        local fam = CB.Data.FIXTURE_BY_KEY[famKey]
        if fam and fam.exclusiveClasses and #fam.exclusiveClasses > 0 then
            for _, cls in ipairs(fam.exclusiveClasses) do
                if (classCounts[cls] or 0) > 0 then
                    if cls == "PALADIN" then
                        if paladinBudget > 0 then
                            paladinBudget = paladinBudget - 1
                            coverage[famKey] = {
                                hardSkipped = not fam.softExclusive,
                                softDemoted = fam.softExclusive,
                                coveredBy = cls,
                            }
                        end
                    else
                        coverage[famKey] = {
                            hardSkipped = not fam.softExclusive,
                            softDemoted = fam.softExclusive,
                            coveredBy = cls,
                        }
                    end
                    break
                end
            end
        end
    end

    return coverage
end

local function SolveOptimalMatching(players, fixtures, edgesByPlayer, maxSlots)
    if maxSlots <= 0 or #players == 0 or #fixtures == 0 then
        return {}
    end

    local P = #players
    local F = #fixtures
    local SOURCE = 1
    local SINK = 2 + P + F
    local numNodes = SINK

    local adj = {}
    for i = 1, numNodes do adj[i] = {} end

    local function addEdge(u, v, cap, cost)
        local fwd = { to = v, cap = cap, cost = cost, rev = #adj[v] + 1 }
        local bwd = { to = u, cap = 0, cost = -cost, rev = #adj[u] + 1 }
        table.insert(adj[u], fwd)
        table.insert(adj[v], bwd)
        return fwd
    end

    for pi = 1, P do
        addEdge(SOURCE, 1 + pi, 1, 0)
    end

    for fi = 1, F do
        addEdge(1 + P + fi, SINK, 1, 0)
    end

    local playerFixtureEdges = {}
    for pi = 1, P do
        local pName = players[pi]
        local pEdges = edgesByPlayer[pName]
        if pEdges then
            for fi = 1, F do
                local fKey = fixtures[fi]
                local edgeInfo = pEdges[fKey]
                if edgeInfo then
                    local e = addEdge(1 + pi, 1 + P + fi, 1, -edgeInfo.weight)
                    table.insert(playerFixtureEdges, {
                        player = pName,
                        family = fKey,
                        edge = e,
                        info = edgeInfo,
                    })
                end
            end
        end
    end

    local INF = 1e18
    for _ = 1, maxSlots do
        local dist = {}
        local parentNode = {}
        local parentEdge = {}
        local inQueue = {}
        for i = 1, numNodes do
            dist[i] = INF
            inQueue[i] = false
        end

        dist[SOURCE] = 0
        local queue = { SOURCE }
        local qHead = 1
        inQueue[SOURCE] = true

        while qHead <= #queue do
            local u = queue[qHead]
            qHead = qHead + 1
            inQueue[u] = false

            for idx, e in ipairs(adj[u]) do
                if e.cap > 0 and dist[u] + e.cost < dist[e.to] then
                    dist[e.to] = dist[u] + e.cost
                    parentNode[e.to] = u
                    parentEdge[e.to] = idx
                    if not inQueue[e.to] then
                        inQueue[e.to] = true
                        table.insert(queue, e.to)
                    end
                end
            end
        end

        if dist[SINK] >= 0 then
            break
        end

        local cur = SINK
        while cur ~= SOURCE do
            local prev = parentNode[cur]
            local eIdx = parentEdge[cur]
            local e = adj[prev][eIdx]
            e.cap = e.cap - 1
            adj[cur][e.rev].cap = adj[cur][e.rev].cap + 1
            cur = prev
        end
    end

    local matched = {}
    for _, item in ipairs(playerFixtureEdges) do
        if item.edge.cap == 0 then
            table.insert(matched, {
                player = item.player,
                family = item.family,
                tier = item.info.tier,
                status = item.info.status,
                weight = item.info.weight,
                softDemoted = item.info.softDemoted,
                coveredBy = item.info.coveredBy,
            })
        end
    end

    return matched
end

function CB.Coordinator.ComputePlan(opts)
    local roster = opts.roster or {}
    local peers = opts.peers or {}
    local placed = opts.placed or {}
    local manualOverrides = opts.manualOverrides or {}
    local includeStash = opts.includeStash ~= false
    local skipClassBuffs = opts.skipClassBuffs ~= false
    local disabledFixtures = opts.disabledFixtures or {}
    local priorityOrder = opts.priorityOrder or CB.Data.DEFAULT_PRIORITY_ORDER

    local sortedPeerNames = {}
    for name in pairs(peers) do
        table.insert(sortedPeerNames, name)
    end
    table.sort(sortedPeerNames)

    local fireDef, placer = ResolveFireAndPlacer(opts.fireSize, sortedPeerNames, peers, roster, includeStash)
    local totalSlots = fireDef.slots

    local classCounts = CountClassesInRoster(roster)
    local classCoverage = EvaluateClassCoverage(priorityOrder, classCounts, skipClassBuffs)

    local priorityRank = {}
    for idx, famKey in ipairs(priorityOrder) do
        priorityRank[famKey] = idx
    end

    local usedPlayers = {}
    local usedFamilies = {}
    local fixedAssignments = {}

    local placedKeys = {}
    for famKey in pairs(placed) do
        table.insert(placedKeys, famKey)
    end
    table.sort(placedKeys, function(a, b)
        return (priorityRank[a] or 999) < (priorityRank[b] or 999)
    end)

    for _, famKey in ipairs(placedKeys) do
        if #fixedAssignments < totalSlots and CB.Data.FIXTURE_BY_KEY[famKey] then
            local raw = placed[famKey]
            local who = type(raw) == "table" and raw.player or raw
            local cap = who and peers[who]
            local tier = (type(raw) == "table" and raw.tier)
                or (cap and cap.fixtures and cap.fixtures[famKey] and cap.fixtures[famKey].tier)
                or 1
            local expiresAt = type(raw) == "table" and raw.expiresAt or nil
            table.insert(fixedAssignments, {
                player = who,
                family = famKey,
                tier = tier,
                status = "PLACED",
                expiresAt = expiresAt,
                locked = true,
            })
            if who then usedPlayers[who] = true end
            usedFamilies[famKey] = true
        end
    end

    local overrideSlots = {}
    for slotIdx in pairs(manualOverrides) do
        table.insert(overrideSlots, slotIdx)
    end
    table.sort(overrideSlots)

    for _, slotIdx in ipairs(overrideSlots) do
        local ov = manualOverrides[slotIdx]
        if ov and ov.player and ov.family and not usedPlayers[ov.player] and not usedFamilies[ov.family] and #fixedAssignments < totalSlots then
            local cap = peers[ov.player]
            local fInfo = cap and cap.fixtures and cap.fixtures[ov.family]
            table.insert(fixedAssignments, {
                player = ov.player,
                family = ov.family,
                tier = fInfo and fInfo.tier or 1,
                status = fInfo and fInfo.status or CB.Data.STATUS.NO_MATS,
                isManual = true,
            })
            usedPlayers[ov.player] = true
            usedFamilies[ov.family] = true
        end
    end

    local candidatePlayers = {}
    for _, name in ipairs(sortedPeerNames) do
        local member = roster[name]
        if (not member or member.isOnline ~= false) and not usedPlayers[name] then
            table.insert(candidatePlayers, name)
        end
    end

    local candidateFixtures = {}
    local skippedByClass = {}
    for _, famKey in ipairs(priorityOrder) do
        if CB.Data.FIXTURE_BY_KEY[famKey] and not disabledFixtures[famKey] and not usedFamilies[famKey] then
            local cov = classCoverage[famKey]
            if cov and cov.hardSkipped then
                table.insert(skippedByClass, {
                    family = famKey,
                    coveredBy = cov.coveredBy,
                })
            else
                table.insert(candidateFixtures, famKey)
            end
        end
    end

    local maxRank = #priorityOrder + 2
    local edgesByPlayer = {}
    for _, pName in ipairs(candidatePlayers) do
        local cap = peers[pName]
        if cap and cap.fixtures then
            edgesByPlayer[pName] = {}
            for _, famKey in ipairs(candidateFixtures) do
                local fInfo = cap.fixtures[famKey]
                if fInfo and IsStatusEligible(fInfo.status, includeStash) then
                    local rank = priorityRank[famKey] or maxRank
                    local cov = classCoverage[famKey]
                    local baseWeight = (maxRank - rank) * 10000
                    if cov and cov.softDemoted then
                        baseWeight = math.floor(baseWeight / 20) + 100
                    end
                    local bagsBonus = (fInfo.status == CB.Data.STATUS.READY_BAGS) and 500 or 0
                    local tierBonus = (tonumber(fInfo.tier) or 1) * 50

                    edgesByPlayer[pName][famKey] = {
                        weight = baseWeight + bagsBonus + tierBonus,
                        tier = tonumber(fInfo.tier) or 1,
                        status = fInfo.status,
                        softDemoted = cov and cov.softDemoted or false,
                        coveredBy = cov and cov.coveredBy or nil,
                    }
                end
            end
        end
    end

    local remainingSlots = totalSlots - #fixedAssignments
    local matched = SolveOptimalMatching(candidatePlayers, candidateFixtures, edgesByPlayer, remainingSlots)

    local allAssigned = {}
    for _, a in ipairs(fixedAssignments) do
        table.insert(allAssigned, a)
    end
    for _, m in ipairs(matched) do
        table.insert(allAssigned, m)
    end

    table.sort(allAssigned, function(a, b)
        if (a.status == "PLACED") ~= (b.status == "PLACED") then
            return a.status == "PLACED"
        end
        local ra = priorityRank[a.family] or 999
        local rb = priorityRank[b.family] or 999
        if ra ~= rb then return ra < rb end
        return (a.player or "") < (b.player or "")
    end)

    local assignments = {}
    for i = 1, totalSlots do
        local entry = allAssigned[i]
        if entry then
            entry.slotIndex = i
            assignments[i] = entry
        else
            assignments[i] = {
                slotIndex = i,
                player = nil,
                family = nil,
                tier = nil,
                status = "EMPTY",
            }
        end
    end

    return {
        fireDef = fireDef,
        slots = totalSlots,
        placer = placer,
        assignments = assignments,
        filledCount = #allAssigned,
        skippedByClass = skippedByClass,
        classCounts = classCounts,
    }
end
