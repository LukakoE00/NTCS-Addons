
local function RefreshDescription(item)

    if item == nil then return end

    -- regex bullshit magic
    local description = string.match(","..item.Tags..",", ",des/([^,]*),")

    if description ~= nil and item.Description ~= description then
        item.Description = description
    end
end

local function RefreshAllDescriptions()
    for item in Item.ItemList do
        if string.sub(item.Prefab.Identifier.Value, 1, 10) == "custompill" then
            RefreshDescription(item)
        end
    end
end

Hook.Add("roundStart", "NTCS_Pharmacy.RefreshDescriptions", function()
    Timer.Wait(RefreshAllDescriptions, 1000)
end)

-- pills spawned mid-round (crafted, renamed, bought); fired by the OnSpawn effect in XML/items.xml
Hook.Add("NTCS_Pharmacy.OnPillSpawned", "NTCS_Pharmacy.RefreshDescription", function(effect, deltaTime, item)
    RefreshDescription(item)
end)

-- lua reloaded mid-round
if Game.RoundStarted then RefreshAllDescriptions() end
