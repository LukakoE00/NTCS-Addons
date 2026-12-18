local affLoader = NTCS.AfflictionsLoader(NTCS_Lobotomy.Name)
local builder = NTCS.AfflictionPrefabBuilder()

affLoader:Register(
    builder:New("lobo_infinitepsychosis")
    :SetStrengths(0,2,0)
    :IsLimbSpecific(true)
    :SetPriority(NTCS.AfflictionsPriority.LOW)
    :SetUpdateAction(function(C, ID, Limb, dT)
        C:AddAfflictionLimb("psychosis", Limb, 100) -- might want to reduce this for compatibility with Nanites
    end)
    :Build()
)

affLoader:Register(
    builder:New("lobo_paralysis")
    :SetStrengths(0,2,0)
    :IsLimbSpecific(true)
    :SetPriority(NTCS.AfflictionsPriority.LOW)
    :SetUpdateAction(function(C, ID, Limb, dT)
        C:AddAfflictionLimb("givein", Limb, 1 * dT)
    end)
    :Build()
)

affLoader:Register(
    builder:New("lobo_nausea")
    :SetStrengths(0,2,0)
    :IsLimbSpecific(true)
    :SetUpdateAction(function(C, ID, Limb, dT) -- Chance based affliction stay on HIGH priority to not skew the chances
        if NTCS.HF.Chance(0.2) then
            C:SetSymptomTrue("nausea_nt", 4)
        end
    end)
    :Build()
)

affLoader:Register(
    builder:New("lobo_randomarrest")
    :SetStrengths(0,2,0)
    :IsLimbSpecific(true)
    :SetUpdateAction(function(C, ID, Limb, dT) -- Chance based affliction stay on HIGH priority to not skew the chances
        if NTCS.HF.Chance(0.025 * dT) then
            C:AddAffliction("respiratoryarrest", 100)
        end
    end)
    :Build()
)

affLoader:Register(
    builder:New("lobo_randomuncon")
    :SetStrengths(0,2,0)
    :IsLimbSpecific(true)
    :SetUpdateAction(function(C, ID, Limb, dT) -- Chance based affliction stay on HIGH priority to not skew the chances
        if NTCS.HF.Chance(0.05) then
            C:SetSymptomTrue("unconsciousness", 5)
        end
    end)
    :Build()
)

affLoader:Register(
    builder:New("lobo_constantpain")
    :SetStrengths(0,2,0)
    :IsLimbSpecific(true)
    :SetPriority(NTCS.AfflictionsPriority.LOW)
    :SetUpdateAction(function(C, ID, Limb, dT)
        if not C:HasAffliction("analgesia") and not C:HasAffliction("lobo_nopain") then
            C:SetSymptomTrue("intensepain", 4, LimbType.Head) --head
            C:SetSymptomTrue("intensepain", 4, LimbType.Torso) --torso
            C:SetSymptomTrue("intensepain", 4, LimbType.RightArm) --right arm
            C:SetSymptomTrue("intensepain", 4, LimbType.LeftArm) --left arm
            C:SetSymptomTrue("intensepain", 4, LimbType.RightLeg) --right leg
            C:SetSymptomTrue("intensepain", 4, LimbType.LeftLeg) --left leg
        end
    end)
    :Build()
) 