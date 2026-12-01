
NOW=100
CLIENTS={}
BUS={}
local methods={}
local function widget(client)
    local w={scripts={},events={},shown=true,width=0,height=0}
    setmetatable(w,{__index=function(_,key)
        if methods[key] then return methods[key] end
        if key:match('^[A-Z]') then return function() end end
    end})
    client.widgets[#client.widgets+1]=w
    return w
end
function methods:SetScript(k,f) self.scripts[k]=f end
function methods:GetScript(k) return self.scripts[k] end
function methods:SetSize(width,height)
    if self.bounds then
        width=math.max(self.bounds[1],math.min(self.bounds[3],width))
        height=math.max(self.bounds[2],math.min(self.bounds[4],height))
    end
    self.width=width; self.height=height
    if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self,width,height) end
end
function methods:SetWidth(width) self.width=width end
function methods:SetHeight(height) self.height=height end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetResizeBounds(...) self.bounds={...} end
function methods:SetMinResize(width,height) self.bounds={width,height,1200,900} end
function methods:SetMaxResize(width,height) self.bounds[3]=width; self.bounds[4]=height end
function methods:StartSizing(corner) self.sizing=corner end
function methods:StopMovingOrSizing() self.sizing=nil end
function methods:SetPoint(...) self.point={...} end
function methods:ClearAllPoints() self.point=nil end
function methods:GetVerticalScroll() return self.offset or 0 end
function methods:SetVerticalScroll(offset) self.offset=offset end
function methods:GetFrameLevel() return 1 end
function methods:GetCenter() return 100,100 end
function methods:GetEffectiveScale() return 1 end
function methods:IsShown() return self.shown end
function methods:Show() self.shown=true end
function methods:Hide()
    local shown=self.shown; self.shown=false
    if shown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetShown(shown) if shown then self:Show() else self:Hide() end end
function methods:RegisterEvent(k) self.events[k]=true end
function methods:CreateFontString() return widget(self.client) end
function methods:CreateTexture() return widget(self.client) end
function methods:SetText(s) assert(type(s)=='string'); self.text=s end
function methods:GetText() return self.text or "" end
function methods:SetChecked(value) self.checked=not not value end
function methods:GetChecked() return self.checked or false end
function methods:GetPoint() return 'CENTER',nil,'CENTER',0,0 end
function NewClient(first,last,skinner)
    local c={first=first,last=last,skin=skinner,widgets={},tickers={},money=100000,online=true,logs={},world={},nameplates={},sounds=0}
    CLIENTS[#CLIENTS+1]=c
    c.members={c}
    local env=setmetatable({},{__index=_G})
    env._G=env
    env.SlashCmdList={}; env.StaticPopupDialogs={}; env.UIParent={}
    env.Minimap=widget(c); env.Minimap.client=c; env.Minimap:SetSize(140,140)
    env.GameTooltip=widget(c); env.GameTooltip.client=c
    env.GetCursorPosition=function() return c.cursorX or 200,c.cursorY or 100 end
    env.print=function(s) c.logs[#c.logs+1]=s end
    env.CreateFrame=function(_,name) local w=widget(c); w.client=c; if name then env[name]=w end; return w end
    -- Children must retain their client's method context.
    local oldCreate=widget
    env.GetTime=function() return NOW end
    env.GetServerTime=function() return 1795954400+math.floor(NOW) end
    env.GetBuildInfo=function() return c.clientVersion or '1.60.1','71091','Nov 2026',c.clientInterface or 16001 end
    env.GetMoney=function() return c.money end
    env.GetNormalizedRealmName=function() return '' end
    env.RegionalUniqueNamesEnabled=function() return true end
    local function unit(u)
        if u=='player' then return c end
        if c.world[u] then return c.world[u] end
        local raidIndex=tonumber(u:match('^raid(%d+)$'))
        if raidIndex then return c.members[raidIndex] end
        local n=tonumber(u:match('party(%d+)'))
        if n then local j=0; for _,other in ipairs(c.members) do if other~=c then j=j+1; if j==n then return other end end end end
    end
    env.UnitFullName=function(u) local x=unit(u); if x then return x.first,x.last end end
    env.UnitNameUnmodified=env.UnitFullName
    env.UnitExists=function(u) return unit(u)~=nil end
    env.UnitIsDead=function(u) local x=unit(u); return x and x.dead==true or false end
    env.UnitIsPlayer=function(u) local x=unit(u); return x==c or x and x.player==true or false end
    env.CanLootUnit=function(guid)
        if c.lootUnknown then return nil end
        for _,x in pairs(c.world) do if x.guid==guid then return x.hasLoot==true,false end end
        return false,false
    end
    env.GetInstanceInfo=function() return c.instanceName or 'World',c.instanceType or 'none',1,'Normal',5,false,false,c.instanceID or 0 end
    env.InCombatLockdown=function() return c.combat or false end
    env.UnitGUID=function(u) local x=unit(u); return x and x.guid end
    env.UnitIsDeadOrGhost=function() return c.dead or false end
    env.UNIT_SKINNABLE_LEATHER='Skinnable'
    env.C_TooltipInfo={GetUnit=function(u)
        local x=unit(u)
        if x and x.skinnable then return {lines=x.lines or {{leftText=env.UNIT_SKINNABLE_LEATHER}}} end
        return {lines={{leftText='Ordinary corpse'}}}
    end}
    env.C_NamePlate={GetNamePlates=function() return c.nameplates end}
    env.SOUNDKIT={RAID_WARNING=8959}
    env.PlaySound=function(id,channel) assert(id==8959 and channel=='Master'); c.sounds=c.sounds+1; return true end
    env.UnitIsConnected=function(u) local x=unit(u); return x and x.online end
    env.LE_PARTY_CATEGORY_INSTANCE=2
    env.IsInGroup=function(category)
        if category==2 then return c.instanceGroup==true end
        return #c.members>1
    end
    env.IsInRaid=function() return c.raidGroup==true end
    env.GetNumGroupMembers=function() return #c.members end
    env.GetNumSubgroupMembers=function() return #c.members-1 end
    env.GetProfessions=function() if c.skin then return 1,nil,3 end; return nil,nil,3 end
    env.GetProfessionInfo=function(index) return 'test',nil,300,300,nil,nil,index==1 and 393 or 185 end
    env.LOOT_ITEM_SELF="You receive loot: %s."
    env.LOOT_ITEM_SELF_MULTIPLE="You receive loot: %sx%d."
    env.LOOT_ITEM_PUSHED_SELF="You receive item: %s."
    env.LOOT_ITEM_PUSHED_SELF_MULTIPLE="You receive item: %sx%d."
    c.loot={}; c.tsmPrice=1750; c.auctionPrice=900
    env.GetNumLootItems=function() return #c.loot end
    env.GetLootSlotLink=function(i) return c.loot[i] and c.loot[i].link end
    env.GetLootSlotInfo=function(i) return nil,nil,c.loot[i] and c.loot[i].quantity end
    env.TSM_API={ToItemString=function(link) return 'i:'..link:match('item:(%d+)') end,
        GetCustomPriceValue=function(source,item) c.lastPriceSource=source; c.lastPriceItem=item; return c.tsmPrice end}
    env.Auctionator={API={v1={GetAuctionPriceByItemLink=function(caller,link) assert(caller=='SkinningRotation'); c.lastAuctionLink=link; return c.auctionPrice end}}}
    env.C_Timer={NewTicker=function(_,f) c.tickers[#c.tickers+1]=f end}
    env.C_ChatInfo={InChatMessagingLockdown=function() return c.locked or false end,
        AreOutgoingAddonChatMessagesRestricted=function() return c.realmRestricted or false end,
        RegisterAddonMessagePrefix=function() return 0 end,
        SendAddonMessage=function(prefix,payload,ch)
            assert(#payload<=255)
            c.sendAttempts=(c.sendAttempts or 0)+1
            if c.blockAction then c:fire('ADDON_ACTION_BLOCKED','SkinningRotation','SendAddonMessage'); return 0 end
            if c.sendError then error('synthetic rejection') end
            if c.sendResult and c.sendResult~=0 then return c.sendResult end
            BUS[#BUS+1]={from=c,prefix=prefix,payload=payload,ch=ch}
            return 0
        end}
    env.StaticPopup_Show=function(key) env.StaticPopupDialogs[key].OnAccept() end
    c.env=env
    function c:fire(event,...)
        for _,w in ipairs(self.widgets) do
            if w.events[event] and w.scripts.OnEvent then w.scripts.OnEvent(w,event,...) end
        end
    end
    function c:command(s) self.env.SlashCmdList.SKINNINGROTATION(s) end
    function c:text(needle)
        for _,w in ipairs(self.widgets) do if type(w.text)=='string' and w.text:find(needle,1,true) then return w.text end end
    end
    function c:load(saved)
        self.env.SkinningRotationDB=saved
        local chunk
        if loadstring then chunk=assert(loadstring(SOURCE)); setfenv(chunk,self.env)
        else chunk=assert(load(SOURCE,"addon","t",self.env)) end
        chunk()
        self:fire('PLAYER_LOGIN')
    end
    return c
end
-- Methods used by nested texture/font widgets retain the owning client.
function methods:CreateFontString() local w=widget(self.client); w.client=self.client; return w end
function methods:CreateTexture() local w=widget(self.client); w.client=self.client; return w end
function Group(...)
    local members={...}
    for _,c in ipairs(members) do c.members=members end
    for _,c in ipairs(members) do if c.env.SkinningRotationDB then c:fire('GROUP_ROSTER_UPDATE') end end
end
function Flush()
    local count=0
    while #BUS>0 do
        count=count+1; assert(count<500,'message loop')
        local p=table.remove(BUS,1)
        for _,c in ipairs(p.from.members) do
            if c.env.SkinningRotationDB then c:fire('CHAT_MSG_ADDON',p.prefix,p.payload,p.ch,p.from.first..' '..p.from.last) end
        end
    end
end
function Tick(seconds)
    NOW=NOW+(seconds or 4)
    for _,c in ipairs(CLIENTS) do for _,f in ipairs(c.tickers) do f() end end
    Flush()
end
function Farm()
    local a=NewClient('Ada','Skinner',true)
    local b=NewClient('Bob','Skinner',true)
    local n=NewClient('Cy','Observer',false)
    Group(a,b,n); a:load(); b:load(); n:load(); Flush(); Tick()
    return a,b,n
end

LOOT_COUNTER=0
function SkinLoot(c,id,quantity)
    LOOT_COUNTER=LOOT_COUNTER+1
    local guid='loot-cast-'..LOOT_COUNTER
    local link='|cnIQ1:|Hitem:'..id..'::::::::60::::::::|h[Test Leather]|h|r'
    c.loot={{link=link,quantity=quantity}}
    c:fire('UNIT_SPELLCAST_START','player',guid,8613)
    c:fire('UNIT_SPELLCAST_SUCCEEDED','player',guid,8613)
    c:fire('LOOT_READY')
    c:fire('CHAT_MSG_LOOT',string.format(quantity==1 and c.env.LOOT_ITEM_SELF or c.env.LOOT_ITEM_SELF_MULTIPLE,link,quantity))
    c:fire('LOOT_CLOSED'); c.loot={}
    return link
end
function Value(c) return c.env.SkinningValue.New(c.env.SkinningRotationDB).total end
function Missing(c) return c.env.SkinningValue.New(c.env.SkinningRotationDB).missing end
function Corpse(c,token,guid)
    local body={dead=true,player=false,skinnable=true,guid=guid or 'Creature-0-1-2-3-1234-000001'}
    c.world[token or 'mouseover']=body
    return body
end

