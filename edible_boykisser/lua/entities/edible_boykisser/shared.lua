AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Edible Boykisser"
ENT.Spawnable = true
ENT.Category = "Novimatrem"

if SERVER then
    -- Helper: mark an entity and its children as edible and point them to the ragdoll root
    local function TagRagdollAndChildren(ragdoll, ownerSent)
        if not IsValid(ragdoll) then return end

        ragdoll.EdibleBoykisser = true
        ragdoll.EB_Owner = ownerSent
        ragdoll:SetUseType(SIMPLE_USE)

        -- Some ragdolls create child physics entities; tag them too so traces hit them reliably
        local children = ragdoll:GetChildren()
        if children and #children > 0 then
            for _, child in ipairs(children) do
                if IsValid(child) then
                    child.EdibleBoykisser = true
                    child.EB_Owner = ragdoll
                    if child.SetUseType then
                        child:SetUseType(SIMPLE_USE)
                    end
                end
            end
        end
    end

    -- Shared "eat" logic. Handles both the SENT and its ragdoll/children,
    -- and prevents double-healing if multiple hooks fire.
    local function TryEat(ply, ent)
        if not IsValid(ply) or not ply:IsPlayer() then return false end
        if ply:Health() <= 0 then return false end
        if not IsValid(ent) then return false end

        -- If we hit a child piece, follow EB_Owner up to the ragdoll root (or SENT)
        local target = ent
        if IsValid(target.EB_Owner) then
            target = target.EB_Owner
        end

        -- If the target is still a child (rare), try one more hop
        if IsValid(target.EB_Owner) and target.EB_Owner ~= target then
            target = target.EB_Owner
        end

        if not IsValid(target) or not target.EdibleBoykisser then return false end
        if target.EB_Consumed then return false end

        -- Mark consumed on the ragdoll root and any linked pieces to avoid races
        target.EB_Consumed = true

        -- If the ragdoll has children, mark them consumed too
        local children = target:GetChildren()
        if children and #children > 0 then
            for _, child in ipairs(children) do
                if IsValid(child) then
                    child.EB_Consumed = true
                end
            end
        end

        -- Heal the player
        ply:SetHealth(math.min(ply:GetMaxHealth(), ply:Health() + 25))

        -- Remove the owning SENT (which removes the ragdoll via DeleteOnRemove)
        local ownerSent = target.EB_Owner
        if IsValid(ownerSent) and ownerSent ~= target then
            ownerSent.EB_Consumed = true
            ownerSent:Remove()
        else
            -- If target is the SENT itself, remove it
            target:Remove()
        end

        return true
    end

    -- Primary hook: fires when the engine recognizes the entity as useable.
    hook.Add("PlayerUse", "EdibleBoykisser_Use", function(ply, ent)
        if TryEat(ply, ent) then return true end
    end)

    -- Fallback hook: fires on +use keypress and does its own trace.
    hook.Add("KeyPress", "EdibleBoykisser_KeyPress", function(ply, key)
        if key ~= IN_USE then return end
        if not IsValid(ply) then return end

        local tr = util.TraceLine({
            start  = ply:EyePos(),
            endpos = ply:EyePos() + ply:GetAimVector() * 100,
            filter = ply,
            mask = MASK_SHOT -- ensure we hit physics pieces
        })

        local ent = tr.Entity
        if not IsValid(ent) then return end

        -- Try the traced entity, then its owner (in case the trace landed on a child physics object).
        if TryEat(ply, ent) then return end
        if IsValid(ent.EB_Owner) then
            TryEat(ply, ent.EB_Owner)
        end
    end)

    function ENT:Initialize()
        -- Make the SENT itself invisible and non-colliding.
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

        -- Tag it and its children so our hooks recognize any piece that gets traced
        TagRagdollAndChildren(ragdoll, self)

        -- Keep a reference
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

