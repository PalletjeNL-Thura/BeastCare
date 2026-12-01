-- BeastCare Pet Ability Guide module.
-- Load this file after BeastCare.lua and BeastCare_Abilities.lua in the .toc.

BeastCare = BeastCare or {}

local ADDON_NAME = "BeastCare"

local function PrintMessage(message)
    DEFAULT_CHAT_FRAME:AddMessage(
        string.format("|cff33ff99%s:|r %s", ADDON_NAME, message)
    )
end

local function GetPetFamily()
    if not UnitExists("pet") then
        return "Unknown"
    end
    return UnitCreatureFamily("pet") or "Unknown"
end

local abilityReportWindow
local abilityReportText
local abilityReportContent

local function ShowAbilityReport(lines)
    if not abilityReportWindow then
        local window = CreateFrame(
            "Frame",
            "BeastCareAbilityReportWindow",
            UIParent,
            "BasicFrameTemplateWithInset"
        )
        window:SetSize(790, 600)
        window:SetPoint("CENTER")
        window:SetFrameStrata("DIALOG")
        window:SetMovable(true)
        window:EnableMouse(true)
        window:RegisterForDrag("LeftButton")
        window:SetClampedToScreen(true)
        window:SetScript("OnDragStart", window.StartMoving)
        window:SetScript("OnDragStop", window.StopMovingOrSizing)

        if window.TitleText then
            window.TitleText:SetText("BeastCare - Pet Ability Guide")
        end

        local scrollFrame = CreateFrame(
            "ScrollFrame",
            "BeastCareAbilityReportScrollFrame",
            window,
            "UIPanelScrollFrameTemplate"
        )
        scrollFrame:SetPoint("TOPLEFT", window, "TOPLEFT", 18, -42)
        scrollFrame:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -36, 18)

        local content = CreateFrame("Frame", nil, scrollFrame)
        content:SetWidth(718)
        content:SetHeight(1)
        scrollFrame:SetScrollChild(content)

        local text = content:CreateFontString(
            nil,
            "ARTWORK",
            "GameFontHighlightSmall"
        )
        text:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        text:SetWidth(700)
        text:SetJustifyH("LEFT")
        text:SetJustifyV("TOP")
        text:SetWordWrap(true)
        text:SetSpacing(2)

        abilityReportWindow = window
        abilityReportText = text
        abilityReportContent = content
        window.scrollFrame = scrollFrame
    end

    if abilityReportWindow.TitleText then
        abilityReportWindow.TitleText:SetText("BeastCare - Pet Ability Guide")
    end
    abilityReportText:SetText(table.concat(lines, "\n"))
    abilityReportContent:SetHeight(math.max(1, abilityReportText:GetStringHeight() + 8))
    abilityReportWindow:Show()
    abilityReportWindow:Raise()
    abilityReportWindow.scrollFrame:SetVerticalScroll(0)
end

-- Ability guide helpers.
-- Beast Training must be open for GetTrainerServiceInfo to return
-- the Hunter's currently unlocked ranks.

local function NormalizeAbilityName(name)
    if type(name) ~= "string" then
        return ""
    end

    name = string.lower(name)
    name = string.gsub(name, "[^%w]", "")

    return name
end

local function GetAbilityRankKey(name, rank)
    return NormalizeAbilityName(name) .. ":" .. tostring(rank)
end

local function GetTrainerAbilityRanks()
    local unlocked = {}

    if type(GetNumTrainerServices) ~= "function"
        or type(GetTrainerServiceInfo) ~= "function"
    then
        return unlocked, false
    end

    local success, serviceCount = pcall(GetNumTrainerServices)
    if not success or type(serviceCount) ~= "number" or serviceCount <= 0 then
        return unlocked, false
    end

    local database = BeastCare and BeastCare.Abilities
    if type(database) ~= "table" then
        return unlocked, true
    end

    local function ExtractRank(text, allowTrailingNumber)
        if type(text) ~= "string" then
            return nil
        end

        -- Prefer an explicit rank label to avoid mistaking pet level/cost for rank.
        local rank = tonumber(string.match(text, "[Rr]ank%s*(%d+)"))
        if rank then
            return rank
        end

        -- Some client builds return a bare rank string such as "1".
        if string.match(text, "^%s*%d+%s*$") then
            return tonumber(text)
        end

        -- Only accept a trailing number from the service name itself.
        if allowTrailingNumber then
            return tonumber(string.match(text, "(%d+)%s*$"))
        end

        return nil
    end

    local function FindAbilityKey(serviceName)
        if type(serviceName) ~= "string" then
            return nil
        end

        local normalizedService = NormalizeAbilityName(serviceName)
        for abilityKey, ability in pairs(database) do
            local normalizedAbility = NormalizeAbilityName(ability.name)
            if normalizedService == normalizedAbility
                or string.match(
                    normalizedService,
                    "^" .. normalizedAbility .. "rank%d+$"
                )
            then
                return abilityKey
            end
        end

        return nil
    end

    for index = 1, serviceCount do
        local infoSuccess, name, status, _, requiredLevel, rankText =
            pcall(GetTrainerServiceInfo, index)

        if infoSuccess and type(name) == "string" then
            local abilityKey = FindAbilityKey(name)
            local rank = ExtractRank(rankText, false) or ExtractRank(name, true)

            -- If the name contains a rank suffix, use that rank and strip the
            -- suffix for the ability-name lookup.
            if not abilityKey then
                local baseName = string.gsub(
                    name,
                    "%s*[Rr]ank%s*%d+%s*$",
                    ""
                )
                abilityKey = FindAbilityKey(baseName)
            end

            if abilityKey and rank then
                local ability = database[abilityKey]
                local rankExists = false
                for _, rankData in ipairs(ability.ranks or {}) do
                    if rankData.rank == rank then
                        rankExists = true
                        break
                    end
                end

                if rankExists then
                    unlocked[GetAbilityRankKey(ability.name, rank)] = {
                        name = ability.name,
                        rank = rank,
                        status = status,
                        requiredLevel = requiredLevel,
                    }
                end
            end
        end
    end

    return unlocked, true
end


local function GetPetSpellbookRanks()
    local trained = {}

    if not C_SpellBook
        or type(C_SpellBook.GetSpellBookItemInfo) ~= "function"
        or not Enum
        or not Enum.SpellBookSpellBank
        or not Enum.SpellBookSpellBank.Pet
    then
        return trained
    end

    local petSpellBank = Enum.SpellBookSpellBank.Pet

    for slot = 1, 100 do
        local success, info = pcall(
            C_SpellBook.GetSpellBookItemInfo,
            slot,
            petSpellBank
        )

        if success and type(info) == "table" and info.spellID then
            local databaseEntry

            if BeastCare.AbilityBySpellID then
                databaseEntry = BeastCare.AbilityBySpellID[info.spellID]
            end

            if databaseEntry
                and databaseEntry.name
                and databaseEntry.rank
            then
                local key = GetAbilityRankKey(
                    databaseEntry.name,
                    databaseEntry.rank
                )

                trained[key] = {
                    spellID = info.spellID,
                    name = databaseEntry.name,
                    rank = databaseEntry.rank,
                    isPassive = info.isPassive,
                }
            end
        end
    end

    return trained
end

local function PetFamilyCanLearnAbility(ability, petFamily)
    if not ability or type(ability.learnedBy) ~= "table" then
        return false
    end

    if petFamily == "Unknown" then
        return false
    end

    for _, family in ipairs(ability.learnedBy) do
        if family == petFamily then
            return true
        end
    end

    return false
end

local function FormatTameSource(source)
    if type(source) ~= "table" then
        return "Unknown tame source"
    end

    local description = string.format(
        "%s (%s, level %s) - %s",
        tostring(source.creature or "Unknown creature"),
        tostring(source.family or "unknown family"),
        tostring(source.level or "unknown"),
        tostring(source.zone or "unknown zone")
    )

    return description
end



local function AddTameRecommendations(lines, rankData)
    local recommendations = rankData.recommendedSources
    local selected = {}
    local seen = {}

    local function AddSource(label, source)
        if type(source) ~= "table" then
            return
        end

        local key = tostring(source.creature or "") .. "|" .. tostring(source.zone or "")
        if key == "|" or seen[key] then
            return
        end

        seen[key] = true
        table.insert(selected, { label = label, source = source })
    end

    -- Prefer the faction-specific choices when the data has both.
    if type(recommendations) == "table" then
        AddSource("Alliance", recommendations.Alliance)
        AddSource("Horde", recommendations.Horde)
    end

    -- If faction recommendations are incomplete or unavailable, fill the
    -- remaining slot(s) from the first distinct sources listed in the data.
    if #selected < 2 and type(rankData.sources) == "table" then
        for _, source in ipairs(rankData.sources) do
            if #selected >= 2 then
                break
            end
            AddSource("Suggested", source)
        end
    end

    if #selected == 0 then
        if rankData.noKnownSource then
            table.insert(lines, "      No known tame source.")
        else
            table.insert(lines, "      Tame source not recorded.")
        end
        return
    end

    for _, entry in ipairs(selected) do
        table.insert(lines, string.format(
            "      |cff9fc5e8%s:|r %s",
            entry.label,
            FormatTameSource(entry.source)
        ))
    end
end

local function AddRankToSection(lines, ability, rankData, state, currentPetLevel)
    local detail = string.format(
        "Pet level %d | %d TP",
        rankData.petLevel or 0,
        rankData.trainingCost or 0
    )

    local stateText, stateColor
    if state == "missing" then
        stateText, stateColor = "Hunter has not learned this rank", "|cffff9933"
    elseif state == "pet_knows_unlearned" then
        stateText, stateColor = "Pet knows it; Hunter has not learned it", "|cffff9933"
    elseif state == "unlocked_future" then
        stateText, stateColor = "Unlocked; pet needs more levels", "|cffffff00"
    elseif state == "unlocked" then
        stateText, stateColor = "Ready to train", "|cffffff00"
    elseif state == "trained" then
        stateText, stateColor = "Already trained", "|cff55ff55"
    elseif state == "future" then
        stateText, stateColor = "Pet level too low", "|cffaaaaaa"
    else
        stateText, stateColor = "No known tame source", "|cffaaaaaa"
    end

    table.insert(lines, string.format(
        "  |cffffffff%s - Rank %d|r  %s%s|r  |cffaaaaaa%s|r",
        ability.name,
        rankData.rank,
        stateColor,
        stateText,
        detail
    ))

    if state == "pet_knows_unlearned" then
        table.insert(lines, "      Let your pet use this ability in combat so your Hunter can learn it.")
    elseif state == "unlocked_future" then
        table.insert(lines, string.format(
            "      Your pet is level %d; this rank requires level %d.",
            currentPetLevel or 0,
            rankData.petLevel or 0
        ))
        table.insert(lines, "      Train it at Beast Training once your pet reaches that level.")
    elseif state == "unlocked" then
        table.insert(lines, "      Train this rank onto your pet at Beast Training.")
    elseif state == "no_source" then
        table.insert(lines, "      No known tame source.")
    end
end

function BeastCare.ShowPetAbilities(showOnlyMissing)
    if not UnitExists("pet") then
        PrintMessage("No active pet detected.")
        return
    end

    if type(BeastCare.Abilities) ~= "table" then
        PrintMessage("Ability database is not available. Check .toc load order.")
        return
    end

    local unlocked, trainerIsOpen = GetTrainerAbilityRanks()
    if not trainerIsOpen then
        PrintMessage("Open Beast Training first, then run /bc abilities again.")
        return
    end

    local petName = UnitName("pet") or "Unknown"
    local petFamily = GetPetFamily()
    local petLevel = UnitLevel("pet") or 0
    local trained = GetPetSpellbookRanks()
    local nextRanks = {}
    local futureRanks = {}
    local lowerUnlearnedRanks = {}
    local abilityKeys = {}

    for abilityKey in pairs(BeastCare.Abilities) do
        table.insert(abilityKeys, abilityKey)
    end
    table.sort(abilityKeys)

    for _, abilityKey in ipairs(abilityKeys) do
        local ability = BeastCare.Abilities[abilityKey]
        if PetFamilyCanLearnAbility(ability, petFamily) then
            local highestHunterRank = 0
            for _, rankData in ipairs(ability.ranks or {}) do
                local rankKey = GetAbilityRankKey(ability.name, rankData.rank)
                if unlocked[rankKey] and rankData.rank > highestHunterRank then
                    highestHunterRank = rankData.rank
                end
            end

            -- The next rank is the lowest rank above the highest rank the
            -- Hunter has already unlocked. Pet level does not hide it.
            local nextRankData
            for _, rankData in ipairs(ability.ranks or {}) do
                if rankData.rank > highestHunterRank
                    and (not nextRankData or rankData.rank < nextRankData.rank)
                then
                    nextRankData = rankData
                end
            end

            if not nextRankData and highestHunterRank == 0 then
                for _, rankData in ipairs(ability.ranks or {}) do
                    if not nextRankData or rankData.rank < nextRankData.rank then
                        nextRankData = rankData
                    end
                end
            end

            if nextRankData then
                local rankKey = GetAbilityRankKey(ability.name, nextRankData.rank)
                table.insert(nextRanks, {
                    ability = ability,
                    rankData = nextRankData,
                    alreadyOnPet = trained[rankKey] ~= nil,
                })
            end

            for _, rankData in ipairs(ability.ranks or {}) do
                local rankKey = GetAbilityRankKey(ability.name, rankData.rank)
                local petHasRank = trained[rankKey] ~= nil
                local hunterHasRank = unlocked[rankKey] ~= nil
                local isNextRank = nextRankData and rankData.rank == nextRankData.rank

                if not petHasRank and not isNextRank then
                    if petLevel < (rankData.petLevel or 0) then
                        table.insert(futureRanks, {
                            ability = ability,
                            rankData = rankData,
                        })
                    elseif rankData.rank < (nextRankData and nextRankData.rank or math.huge)
                        and not hunterHasRank
                    then
                        table.insert(lowerUnlearnedRanks, {
                            ability = ability,
                            rankData = rankData,
                        })
                    end
                end
            end
        end
    end

    local lines = {
        string.format("|cffffffff%s|r - %s, level %d", petName, petFamily, petLevel),
        " ",
    }

    local function AddHeading(title)
        table.insert(lines, "|cffffcc00" .. title .. "|r")
    end

    local function AddEntries(entries, state, addRecommendations)
        for _, entry in ipairs(entries) do
            local entryState = state
            if entry.alreadyOnPet then
                entryState = "pet_knows_unlearned"
            end
            AddRankToSection(
                lines,
                entry.ability,
                entry.rankData,
                entryState,
                petLevel
            )
            if addRecommendations then
                if entry.alreadyOnPet then
                    table.insert(lines, "      Your pet already knows this rank; no new tame is needed.")
                else
                    AddTameRecommendations(lines, entry.rankData)
                end
            end
        end
    end

    if #nextRanks > 0 then
        AddHeading("Hunter's Next Rank Ability")
        AddEntries(nextRanks, "missing", true)
    end

    if #futureRanks > 0 then
        if #nextRanks > 0 then table.insert(lines, " ") end
        AddHeading("Pet Level Too Low")
        AddEntries(futureRanks, "future", false)
    end

    if #lowerUnlearnedRanks > 0 then
        if #nextRanks > 0 or #futureRanks > 0 then table.insert(lines, " ") end
        AddHeading("Hunter Can Still Learn These Lower Ranks")
        AddEntries(lowerUnlearnedRanks, "missing", true)
    end

    if #nextRanks == 0 and #futureRanks == 0 and #lowerUnlearnedRanks == 0 then
        table.insert(lines, "No next ranks or lower ranks to show for this pet family.")
    end

    ShowAbilityReport(lines)
end
