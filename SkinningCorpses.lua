-- Short-lived observations of readable skinnable corpses. No world-object scan.
SkinningCorpses = {}
local TTL = 6
local function secret(value)
    if type(issecretvalue)=="function" then
        local ok,result=pcall(issecretvalue,value)
        if not ok or result==true then return true end
    end
    if type(value)=="table" and type(issecrettable)=="function" then
        local ok,result=pcall(issecrettable,value)
        if not ok or result==true then return true end
    end
    return false
end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok and not secret(value) then return value end
end
local function clean(value)
    if secret(value) or type(value)~="string" or #value>512 then return nil end
    return value:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):match("^%s*(.-)%s*$")
end
function SkinningCorpses.ValidGUID(guid)
    return not secret(guid) and type(guid)=="string" and #guid<=100
        and guid:match("^Creature%-%x+%-%x+%-%x+%-%x+%-%x+%-%x+$")~=nil
end
function SkinningCorpses.New(owner)
    owner.corpseAlerts=owner.corpseAlerts~=false
    owner.corpseGlow=owner.corpseGlow~=false
    owner.hideCorpseCombat=owner.hideCorpseCombat~=false
    owner.corpseSound=owner.corpseSound~=false
    local self={reports={},suppressed={},note="Waiting for a readable skinnable corpse",lastSound=-100,lastReport=-100,notified={}}
    function self:Reset()
        self.reports={}; self.suppressed={}; self.notified={}; self.lastReport=-100
    end
    function self:Clear()
        self.reports={}
        for _,marker in pairs(self.markers or {}) do marker:Hide() end
    end
    function self:AfterSkin()
        -- A turn change can arrive before other clients' corpse tooltips update.
        -- Briefly suppress existing observations, without claiming which was skinned.
        local now=GetTime()
        for guid,untilTime in pairs(self.suppressed) do if now>=untilTime then self.suppressed[guid]=nil end end
        for _,report in pairs(self.reports) do self.suppressed[report.guid]=now+TTL end
        self:Clear()
    end
    function self:Match(value)
        local expected=clean(UNIT_SKINNABLE_LEATHER)
        if type(value)=="string" and not secret(value) and value:lower():find("|cffff0000",1,true) then return false end
        local actual=clean(value)
        return expected~=nil and expected~="" and actual==expected
    end
    function self:Tooltip(unit,guid)
        if C_TooltipInfo and type(C_TooltipInfo.GetUnit)=="function" then
            local ok,data=pcall(C_TooltipInfo.GetUnit,unit)
            if not ok or secret(data) then self.note="Tooltip unavailable/restricted"; return false end
            if type(data)=="table" then
                if secret(data.lines) or type(data.lines)~="table" then return false end
                for i=1,math.min(40,#data.lines) do
                    local line=data.lines[i]
                    if not secret(line) and type(line)=="table" and self:Match(line.leftText) then
                        local c=line.leftColor
                        if not secret(c) and type(c)=="table" and not secret(c.r) and not secret(c.g)
                            and type(c.r)=="number" and type(c.g)=="number" and c.r>.8 and c.g<.3 then return false end
                        return true
                    end
                end
                return false
            end
        end
        -- Legacy fallback only reads the visible tooltip for this exact unit.
        if not GameTooltip or read(GameTooltip.IsShown,GameTooltip)~=true or type(GameTooltip.GetUnit)~="function" then return false end
        local ok,_,tipUnit=pcall(GameTooltip.GetUnit,GameTooltip)
        if not ok or secret(tipUnit) or type(tipUnit)~="string" or read(UnitGUID,tipUnit)~=guid then return false end
        local count=read(GameTooltip.NumLines,GameTooltip)
        if type(count)~="number" then return false end
        for i=1,math.min(40,count) do
            local line=_G["GameTooltipTextLeft"..i]
            if line and self:Match(read(line.GetText,line)) then return true end
        end
        return false
    end
    function self:LootCleared(guid)
        -- hasLoot is distinct from canLoot: someone else's remaining loot also blocks Skinning.
        if type(CanLootUnit)~="function" then self.note="Loot readiness API unavailable"; return false end
        local ok,hasLoot=pcall(CanLootUnit,guid)
        if not ok or secret(hasLoot) or hasLoot~=false then
            self.note="Corpse still has loot or loot state is unknown"; return false
        end
        return true
    end
    function self:Inspect(unit)
        if secret(unit) or type(unit)~="string" or read(UnitExists,unit)~=true
            or read(UnitIsDead,unit)~=true or read(UnitIsPlayer,unit)~=false then return nil end
        local guid=read(UnitGUID,unit)
        if not SkinningCorpses.ValidGUID(guid) then self.note="Corpse GUID unavailable/restricted"; return nil end
        if self.suppressed[guid] and GetTime()<self.suppressed[guid] then return nil end
        if self:LootCleared(guid) and self:Tooltip(unit,guid) then return guid end
    end
    function self:Scan()
        self.markers=self.markers or {}
        for _,marker in pairs(self.markers) do marker:Hide() end
        if not owner.corpseAlerts or (owner.hideCorpseCombat and read(InCombatLockdown)==true) then self:Clear(); return end
        local units={"mouseover","target"}
        local plates=C_NamePlate and read(C_NamePlate.GetNamePlates)
        if type(plates)=="table" then
            for i=1,math.min(40,#plates) do
                local plate=plates[i]
                if not secret(plate) and type(plate)=="table" and not secret(plate.namePlateUnitToken)
                    and type(plate.namePlateUnitToken)=="string" then units[#units+1]=plate.namePlateUnitToken end
            end
        end
        local found
        for _,unit in ipairs(units) do
            local ok,guid=pcall(self.Inspect,self,unit)
            if not ok then self.note="Corpse API unavailable/restricted"; guid=nil end
            if guid then
                found=found or {guid=guid,seen=GetTime(),unit=unit}
                if owner.corpseGlow and unit:match("^nameplate") and C_NamePlate and type(C_NamePlate.GetNamePlateForUnit)=="function" then
                    local plate=read(C_NamePlate.GetNamePlateForUnit,unit)
                    if plate then
                        local marker=self.markers[plate]
                        if not marker then
                            marker=plate:CreateTexture(nil,"OVERLAY")
                            marker:SetSize(24,24); marker:SetPoint("BOTTOM",plate,"TOP",0,4)
                            marker:SetTexture("Interface\\Icons\\INV_Misc_Pelt_Wolf_01"); self.markers[plate]=marker
                        end
                        marker:Show()
                    end
                end
                self.note="Confirmed Skinnable tooltip via "..unit
            end
        end
        -- Do not keep refreshing a corpse after it is no longer observed.
        self.reports.self=found
        return found and found.guid
    end
    function self:Receive(sender,guid)
        if not owner.corpseAlerts or not SkinningCorpses.ValidGUID(guid)
            or (self.suppressed[guid] and GetTime()<self.suppressed[guid]) then return false end
        self.reports[sender]={guid=guid,seen=GetTime()}
        return true
    end
    function self:Current(allowed)
        if owner.hideCorpseCombat and read(InCombatLockdown)==true then return nil end
        local localReport=self.reports.self
        if not localReport or self:Inspect(localReport.unit)~=localReport.guid then self.reports.self=nil; return nil end
        return localReport,"self"
    end
    function self:RemoteCurrent(allowed)
        local now=GetTime(); local best,source
        for key,report in pairs(self.reports) do
            if now-report.seen>=TTL or (key~="self" and not allowed(key)) then self.reports[key]=nil
            elseif not best or report.seen>best.seen or key=="self" then best,source=report,key end
        end
        return best,source
    end
    function self:Report()
        local report=self.reports.self
        local now=GetTime()
        if report and now-report.seen<TTL and now-self.lastReport>=2 then
            self.lastReport=now; return report.guid
        end
    end
    function self:Sound(guid)
        local now=GetTime()
        -- Bounded cache and both per-corpse and global cooldowns.
        for key,when in pairs(self.notified) do if now-when>60 then self.notified[key]=nil end end
        if not owner.corpseSound or now-self.lastSound<10 or self.notified[guid] then return end
        if type(PlaySound)~="function" or not SOUNDKIT or type(SOUNDKIT.RAID_WARNING)~="number" then return end
        local ok,played=pcall(PlaySound,SOUNDKIT.RAID_WARNING,"Master")
        if ok and not secret(played) and played~=false then self.lastSound=now; self.notified[guid]=now end
    end
    return self
end

