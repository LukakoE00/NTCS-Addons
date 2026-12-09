-- This file contains a bunch of useful functions that see heavy use in the other scripts.
NTCS_Cybernetics.HF = {} -- Helperfunctions

-- Afflictions that only make sense while the matching cybernetic is equipped.
local AugmentLimbAfflictions = { "ntc_cyberlimb", "ntc_cyberarm", "ntc_cyberleg", "ntc_armspeed", "ntc_legspeed", "ntc_waterproof", "ntc_loosescrews", "ntc_damagedelectronics", "ntc_bentmetal", "ntc_materialloss"}

-- Item identifiers allowed in each limb's prosthetic slot. Value = is this the waterproof variant?
local ValidCyberItems = {
	[LimbType.LeftArm]  = { cyberarm = false, waterproofcyberarm = true },
	[LimbType.RightArm] = { cyberarm = false, waterproofcyberarm = true },
	[LimbType.LeftLeg]  = { cyberleg = false, waterproofcyberleg = true },
	[LimbType.RightLeg] = { cyberleg = false, waterproofcyberleg = true },
}

function NTCS_Cybernetics.UncyberifyLimb(character, limbtype)
	limbtype = NTCS.HF.NormalizeLimbType(limbtype)

	NTCS_Cybernetics.HF.RemoveProsthetic(character, limbtype)

	for _, id in ipairs(AugmentLimbAfflictions) do
		NTCS.HF.SetAfflictionLimb(character, id, limbtype, 0)
	end
end

function NTCS_Cybernetics.HF.LimbIsCyber(character, limbtype)
	return NTCS_Cybernetics.HF.HasProsthetic(character, limbtype) == true
end

function NTCS_Cybernetics.CyberifyLimb(character, limbtype, iswaterproof)
	limbtype = NTCS.HF.NormalizeLimbType(limbtype)

	local isarm = limbtype == LimbType.LeftArm or limbtype == LimbType.RightArm
	local isleg = limbtype == LimbType.LeftLeg or limbtype == LimbType.RightLeg
	if not (isarm or isleg) then return end

	local itemid = (iswaterproof == true and "waterproof" or "") .. (isarm and "cyberarm" or "cyberleg")
	local slot = NTCS.HF.LimbToProstheticSlot(limbtype)

	-- Replace whatever is in the slot, then sever the limb
	NTCS.HF.SetAfflictionLimb(character, "sawedbones", limbtype, 100)
	NTCS_Cybernetics.HF.RemoveProsthetic(character, limbtype)
	NTCS.HF.AmputateLimb(character, limbtype)
	NTCS.HF.SpawnItemPlusFunction(itemid, character.Inventory, slot, character.WorldPosition, nil)
	Timer.Wait(function()
		NTCS.HF.SetAfflictionLimb(character, "sawedbones", limbtype, 0)
	end, 200)
end

-- Returns:
--   nil          limb has no prosthetic slot (Torso/Head)
--   false        slot empty, or holds something that isn't a cybernetic for this limb
--   true, wp     proper cybernetic equipped; wp = true if it is the waterproof variant
function NTCS_Cybernetics.HF.HasProsthetic(character, limbtype)
	limbtype = NTCS.HF.NormalizeLimbType(limbtype)

	local slot = NTCS.HF.LimbToProstheticSlot(limbtype)
	if slot == InvSlotType.None then return nil end
	if character == nil or character.Inventory == nil then return false end

	local item = character.Inventory.GetItemInLimbSlot(slot)
	if item == nil then return false end

	local valid = ValidCyberItems[limbtype]
	if valid == nil then return false end

	local waterproof = valid[item.Prefab.Identifier.Value]
	if waterproof == nil then return false end -- some other prosthetic

	return true, waterproof
end

function NTCS_Cybernetics.HF.RemoveCyberOnlyAfflictions(character, limbtype)
	local equipped = NTCS_Cybernetics.HF.HasProsthetic(character, limbtype)
	if equipped == nil or equipped then return false end

	local normalized = NTCS.HF.NormalizeLimbType(limbtype)

	for _, id in ipairs(AugmentLimbAfflictions) do
		if NTCS.HF.HasAfflictionLimb(character, id, normalized, 0.1) then
			NTCS_Cybernetics.UncyberifyLimb(character, limbtype)
			return true
		end
	end

	return false
end

function NTCS_Cybernetics.HF.RemoveProsthetic(character, limbtype)
	local slot = NTCS.HF.LimbToProstheticSlot(NTCS.HF.NormalizeLimbType(limbtype))
	if slot == InvSlotType.None then return false end
	if character == nil or character.Inventory == nil then return false end

	local item = character.Inventory.GetItemInLimbSlot(slot)
	if item == nil then return false end

	NTCS.HF.RemoveItem(item)
	return true
end

-- ===================== Cyber damage =====================

NTCS_Cybernetics.HF.GetAllCyberDamages = function(targetCharacter, limbtype)
	return {
		ntc_bentmetal = NTCS.HF.GetAfflictionStrengthLimb(targetCharacter, limbtype, "ntc_bentmetal", 0),
		ntc_materialloss = NTCS.HF.GetAfflictionStrengthLimb(targetCharacter, limbtype, "ntc_materialloss", 0),
		ntc_damagedelectronics = NTCS.HF.GetAfflictionStrengthLimb(targetCharacter, limbtype, "ntc_damagedelectronics", 0),
		ntc_loosescrews = NTCS.HF.GetAfflictionStrengthLimb(targetCharacter, limbtype, "ntc_loosescrews", 0),
	}
end

NTCS_Cybernetics.HF.SetAllCyberDamages = function(targetCharacter, limbtype, oldCyberDamages)
	for damageType, damageAmount in pairs(oldCyberDamages) do
		NTCS.HF.SetAfflictionLimb(targetCharacter, damageType, limbtype, damageAmount)
	end
end

function NTCS_Cybernetics.ConvertDamageTypes(character, limbtype, IncomingDamage)
	-- Instead of OnDamaged letting afflictions stick for a single tick, intercept them INSTANTLY!! so it doesnt flash the health bar constantly
	IncomingDamage = IncomingDamage or {}

	if NTCS_Cybernetics.HF.LimbIsCyber(character, limbtype) then
		-- /// fetch stats ///

		local AfflictionsAlreadyOnLimb = {}

		-- Lets say this function is ran by OnDamaged while HumanUpdate hasn't ticked yet to convert already present damage
		-- We may as well do that right now since we're already converting!
		-- Combine Incoming + Present damage and convert!
		local function GetTotalDamageOfType(id)
			AfflictionsAlreadyOnLimb[id] = NTCS.HF.GetAfflictionStrengthLimb(character, limbtype, id, 0)
			return AfflictionsAlreadyOnLimb[id] + (IncomingDamage[id] or 0)
		end

		-- physical damage types
		local bleeding = GetTotalDamageOfType("bleeding")
		local burn = GetTotalDamageOfType("burn")
		local lacerations = GetTotalDamageOfType("lacerations")
		local gunshotwound = GetTotalDamageOfType("gunshotwound")
		local bitewounds = GetTotalDamageOfType("bitewounds")
		local explosiondamage = GetTotalDamageOfType("explosiondamage")
		local blunttrauma = GetTotalDamageOfType("blunttrauma")
		local internaldamage = GetTotalDamageOfType("internaldamage")
		local foreignbody = GetTotalDamageOfType("foreignbody")

		-- cyber stats
		local loosescrews = NTCS.HF.GetAfflictionStrengthLimb(character, limbtype, "ntc_loosescrews", 0)
		local prevloosescrews = loosescrews
		local damagedelectronics = NTCS.HF.GetAfflictionStrengthLimb(character, limbtype, "ntc_damagedelectronics", 0)
		local prevdamagedelectronics = damagedelectronics
		local bentmetal = NTCS.HF.GetAfflictionStrengthLimb(character, limbtype, "ntc_bentmetal", 0)
		local prevbentmetal = bentmetal
		local materialloss = NTCS.HF.GetAfflictionStrengthLimb(character, limbtype, "ntc_materialloss", 0)
		local prevmaterialloss = materialloss

		-- calculate damage conversion

		local function damageChance(val, chance)
			if val > 0.01 and NTCS.HF.Chance(chance) then return val end
			return 0
		end

		loosescrews = loosescrews
			+ 1
				* (0.25 * damageChance(lacerations, 0.75) + 1 * damageChance(explosiondamage, 0.8) + 0.5 * damageChance(
					blunttrauma,
					0.5
				) + 1 * damageChance(internaldamage, 0.75) + 0.5 * damageChance(bitewounds, 0.5) + 0.75 * damageChance(
					foreignbody,
					0.75
				))

		damagedelectronics = damagedelectronics
			+ 0.5
				* (1 + prevmaterialloss / 50)
				* (2 * damageChance(burn, 0.75) + 0.75 * damageChance(gunshotwound, 0.85) + 0.25 * damageChance(
					bitewounds,
					0.5
				) + 0.5 * damageChance(explosiondamage, 0.5) + 1 * damageChance(blunttrauma, 0.5) + 1 * damageChance(
					internaldamage,
					0.75
				) + 0.75 * damageChance(foreignbody, 0.75))

		bentmetal = bentmetal
			+ 1
				* (0.25 * damageChance(burn, 0.85) + 0.25 * damageChance(lacerations, 0.5) + 0.5 * damageChance(
					bitewounds,
					0.5
				) + 1 * damageChance(explosiondamage, 0.85) + 2 * damageChance(blunttrauma, 0.75))

		materialloss = materialloss
			+ (1 + prevloosescrews / 50)
				* (0.5 * damageChance(lacerations, 0.75) + 0.8 * damageChance(gunshotwound, 0.8) + 0.6 * damageChance(
					bitewounds,
					0.7
				) + 1 * explosiondamage + 0.5 * damageChance(foreignbody, 0.8))

		-- /// apply changes ///

		-- remove only what is really on the limb (incoming damage was already zeroed in the hook)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "burn", 0, AfflictionsAlreadyOnLimb.burn, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "bleeding", 0, AfflictionsAlreadyOnLimb.bleeding, 0, 100)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "lacerations", 0, AfflictionsAlreadyOnLimb.lacerations, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "gunshotwound", 0, AfflictionsAlreadyOnLimb.gunshotwound, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "bitewounds", 0, AfflictionsAlreadyOnLimb.bitewounds, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "explosiondamage", 0, AfflictionsAlreadyOnLimb.explosiondamage, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "blunttrauma", 0, AfflictionsAlreadyOnLimb.blunttrauma, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "internaldamage", 0, AfflictionsAlreadyOnLimb.internaldamage, 0, 200)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "foreignbody", 0, AfflictionsAlreadyOnLimb.foreignbody, 0, 100)

		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "ntc_loosescrews", loosescrews, prevloosescrews, 0, 100)
		NTCS.HF.ApplyAfflictionChangeLimb(
			character,
			limbtype,
			"ntc_damagedelectronics",
			damagedelectronics,
			prevdamagedelectronics,
			0,
			100
		)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "ntc_bentmetal", bentmetal, prevbentmetal, 0, 100)
		NTCS.HF.ApplyAfflictionChangeLimb(character, limbtype, "ntc_materialloss", materialloss, prevmaterialloss, 0, 100)

		NTCS.HF.DislocateLimb(character, limbtype, -1000)
		NTCS.HF.BreakLimb(character, limbtype, -1000)
		NTCS.HF.ArteryCutLimb(character, limbtype, -1000)

		NTCS.HF.SetAfflictionLimb(character, "suturedw", limbtype, 0)
	end
end