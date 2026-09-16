AddCSLuaFile() -- Tells the server to send this file to players who join

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Edible Boykisser"
ENT.Spawnable = true
ENT.Category = "Novimatrem"

-- Everything inside here only runs on the Server
if SERVER then
    -- Global +use hook: prop_ragdoll has no Lua Use method of its own,
    -- so we hook into PlayerUse and check our custom flag on the ragdoll.
    hook.Add("PlayerUse", "EdibleBoykisser_Use", function(ply, ent)
        if not IsValid(ent) or not ent.EdibleBoykisser then return end
        if not ply:IsPlayer() then return end
        if ply:Health() <= 0 then return end -- don't "heal" dead players

        local maxHealth = ply:GetMaxHealth()
        ply:SetHealth(math.min(maxHealth, ply:Health() + 25))
        ent:Remove()
        return true -- prevent the default use behavior
    end)

    function ENT:Initialize()
        -- Make the SENT itself invisible and non-colliding.
        -- It exists only to spawn and manage the ragdoll.
        self:SetModel("models/boykisser/npc/boykisser_npc.mdl")
        self:SetNoDraw(true)
        self:DrawShadow(false)
        self:SetSolid(SOLID_NONE)
        self:SetMoveType(MOVETYPE_NONE)
        self:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)

        -- Spawn the actual ragdoll
        local ragdoll = ents.Create("prop_ragdoll")
        ragdoll:SetModel("models/boykisser/npc/boykisser_npc.mdl")
        ragdoll:SetPos(self:GetPos())
        ragdoll:SetAngles(self:GetAngles())
        ragdoll:Spawn()
        ragdoll:Activate()

        -- Tag it so our PlayerUse hook recognizes it, and let it be +used
        ragdoll.EdibleBoykisser = true
        ragdoll:SetUseType(SIMPLE_USE)

        -- Optional: cosmetic tweaks, e.g. if the model has custom skins
        -- ragdoll:SetSkin(0)

        self.Ragdoll = ragdoll

        -- If the SENT is removed for any reason, remove the ragdoll with it
        self:DeleteOnRemove(ragdoll)
    end

    function ENT:Think()
        -- If the ragdoll is gone (e.g. player ate it), remove the SENT too
        if not IsValid(self.Ragdoll) then
            self:Remove()
            return
        end
        self:NextThink(CurTime() + 1)
        return true
    end
end