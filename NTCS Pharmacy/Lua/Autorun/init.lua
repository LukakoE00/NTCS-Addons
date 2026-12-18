
NTCS_Pharmacy = {}
NTCS_Pharmacy.Name="Pharmacy"
NTCS_Pharmacy.Version = "1.0.2h1"
NTCS_Pharmacy.VersionNum = 01000022
NTCS_Pharmacy.Path = table.pack(...)[1]

-- Initialise C# Classes needed
dofile(NTCS_Pharmacy.Path.."/Lua/Library/NeurotraumaLib.lua")
NTCS.Info.RegisterAddon(NTCS_Pharmacy)

local NTLuaEnabledMsg = "Error loading NTCS Pharmacy: Lua Neurotrauma is enabled!"
local NTCSNotEnabledMsg = "Error loading NTCS Pharmacy: It appears Neurotrauma CS isn't loaded!"

-- Serverside + Singleplayer code
if (Game.IsMultiplayer and SERVER) or not Game.IsMultiplayer then

    -- NT is the table initialised in Lua Neurotrauma and not present in NTCS. If this returns true, NT Lua is active.
    if NT ~= nil then
        print(NTLuaEnabledMsg) 
        Game.SendMessage(NTLuaEnabledMsg, ChatMessageType.Server)
        return
    end

    -- If Info cannot be found it's because the initialization line above did not trigger since NTCS isn't active.
    if NTCS.Info == nil then
        print(NTCSNotEnabledMsg)
        Game.SendMessage(NTCSNotEnabledMsg, ChatMessageType.Server)
        return
    end

    dofile(NTCS_Pharmacy.Path.."/Lua/Scripts/Items.lua")
    dofile(NTCS_Pharmacy.Path.."/Lua/Scripts/Pills.lua")

    Timer.Wait(function()
        -- Symbiote patch for pill effects with calyxanide ingredient / husk cure combo
        if NTCS_Symbiote ~= nil then 
            dofile(NTCS_Pharmacy.Path.."/Lua/Scripts/SymbiotePatch.lua")
        end
    end,1)
end

-- Clientside code (singleplayer included)
if CLIENT then
    dofile(NTCS_Pharmacy.Path.."/Lua/Scripts/ClientHooks.lua")
end