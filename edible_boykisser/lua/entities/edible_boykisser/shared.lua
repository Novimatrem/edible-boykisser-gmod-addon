AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Edible Boykisser"
ENT.Spawnable = true
ENT.Category = "Novimatrem"

-- Everything inside here only runs on the Server
if SERVER then
    -- Shared "eat" logic. Handles both the SENT and its ragdoll,
    -- and prevents double-healing if multiple hooks fire.
    local function TryEat(ply, ent)
        if not IsValid(ply) or not ply:IsPlayer() then return false end
        if ply:Health() <= 0 then return false end
        if not IsValid(ent) or not ent.EdibleBoykisser then return false end
        if ent.EB_Consumed then return false end

        ent.EB_Consumed = true

        ply:SetHealth(math.min(ply:GetMaxHealth(), ply:Health() + 25))

        -- Remove the owning SENT (which removes the ragdoll via DeleteOnRemove)
        local owner = ent.EB_Owner
        if IsValid(owner) and owner ~= ent then
            owner.EB_Consumed = true
            owner:Remove()
        else
            ent:Remove()
        end
        return true
    end

    -- Primary hook: fires when the engine recognizes the entity as useable.
    hook.Add("PlayerUse", "EdibleBoykisser_Use", function(ply, ent)
        if TryEat(ply, ent) then return true end
    end)

    -- Fallback hook: fires on +use keypress and does its own trace.
    -- This is what makes it work reliably on dedicated servers where
    -- prop_ragdoll's use type isn't honored by GM:PlayerUse.
    hook.Add("KeyPress", "EdibleBoykisser_KeyPress", function(ply, key)
        if key ~= IN_USE then return end
        if not IsValid(ply) then return end

        local tr = util.TraceLine({
            start  = ply:EyePos(),
            endpos = ply:EyePos() + ply:GetAimVector() * 100,
            filter = ply,
        })

        local ent = tr.Entity
        if not IsValid(ent) then return end

        -- Try the traced entity, then its owner (in case the trace
        -- landed on a child physics object).
        if TryEat(ply, ent) then return end
        if IsValid(ent.EB_Owner) then
            TryEat(ply, ent.EB_Owner)
        end
    end)

    function ENT:Initialize()
        -- Make the SENT itself invisible and non-colliding.
        -- It exists only to spawn and manage the ragdoll.
        self.EdibleBoykisser = true
        self:SetModel("models/boykisser/npc/boykisser_npc.mdl")
        self:SetNoDraw(true)
        self:DrawShadow(false)
        self:SetSolid(SOLID_NONE)
        self:SetMoveType(MOVETYPE_NONE)
        self:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)

        -- Spawn the actual ragdoll
        local ragdoll = ents.Create("prop_ragdoll")
        if not IsValid(ragdoll) then
            self:Remove()
            return
        end

        ragdoll:SetModel("models/boykisser/npc/boykisser_npc.mdl")
        ragdoll:SetPos(self:GetPos())
        ragdoll:SetAngles(self:GetAngles())
        ragdoll:Spawn()
        ragdoll:Activate()

        -- Tag it so our hooks recognize it, and let it be +used
        ragdoll.EdibleBoykisser = true
        ragdoll.EB_Owner       = self
        ragdoll:SetUseType(SIMPLE_USE)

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