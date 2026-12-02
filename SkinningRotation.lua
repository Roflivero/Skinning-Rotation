-- Skinning Rotation 1.5.1 | WoW Forever 1.60.1
local PREFIX = "SkinRotation3"
local SKIN = SkinningValue.SPELLS
local db, me, realm, ready
local skinState, grouped = -1, false
local valuation, corpses, history
local packetSequence = 0
local updateProfession, showOptions
local apiRealm, prefixStatus, lastReceive = "", "not registered", "none"
local rxCount, acceptedCount = 0, 0
local peers, roster = {}, {}
local discovery = {events=0,polls=0,found=0,unreadable=0,last="none"}
local lastCast, lastCastAt, lastSpell, sendStatus = nil, 0, nil, ""
local prefixReady, retryAt, sendRejected = false, 0, false
local commNote, lockdownFlag, realmFlag, clientLabel = "not checked", "not checked", "not checked", "unknown"
local panel = CreateFrame("Frame", "SkinningRotationFrame", UIParent, "BackdropTemplate")
panel:SetSize(460, 340)
panel:SetPoint("CENTER", UIParent, "CENTER", 300, 100)
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:SetResizable(true)
if panel.SetResizeBounds then
    panel:SetResizeBounds(340, 240, 1200, 900)
else
    panel:SetMinResize(340, 240)
    panel:SetMaxResize(1200, 900)
end
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if db then local p, _, rp, x, y = self:GetPoint(); db.pos = {p, rp, x, y} end
end)
panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8", edgeFile="Interface\\Buttons\\WHITE8X8", edgeSize=1})
panel:SetBackdropColor(.045,.065,.09,.96)
panel:SetBackdropBorderColor(.26,.32,.40,1)
panel:Hide()
local function font(template, x, y, width, parent)
    parent = parent or panel
    local f = parent:CreateFontString(nil, "OVERLAY", template)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    f:SetWidth(width or 430); f:SetJustifyH("LEFT"); f:SetWordWrap(false)
    return f
end
local heading = font("GameFontNormal", 12, -10, 280)
heading:SetText("SKINNING ROTATION")
local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", 0, 0); close:SetScript("OnClick", function() db.hidden=true; panel:Hide() end)
local band = panel:CreateTexture(nil,"ARTWORK")
band:SetPoint("TOPLEFT",8,-31); band:SetPoint("TOPRIGHT",-8,-31); band:SetHeight(49)
local turn = font("GameFontNormalLarge", 15, -38, 424)
local sub = font("GameFontHighlightSmall",15,-61,424)
local corpseNotice = font("GameFontHighlightSmall",13,-88,430)
local corpseAlert = CreateFrame("Frame","SkinningRotationCorpseAlert",UIParent,"BackdropTemplate")
corpseAlert:SetSize(420,58); corpseAlert:SetPoint("TOP",UIParent,"TOP",0,-155)
corpseAlert:SetFrameStrata("HIGH"); corpseAlert:EnableMouse(false)
corpseAlert:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
corpseAlert:SetBackdropColor(.04,.07,.05,.94); corpseAlert:SetBackdropBorderColor(.3,.8,.4,1)
local corpseTitle=font("GameFontNormalLarge",12,-10,396,corpseAlert)
local corpseDetail=font("GameFontHighlightSmall",12,-34,396,corpseAlert)
corpseAlert:Hide()
local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -88); scroll:SetPoint("BOTTOMRIGHT", -30, 70)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(414, 1); scroll:SetScrollChild(content)
local rows, valueRows = {}, {}
for i=1,40 do
    rows[i]=font("GameFontHighlightSmall",2,-(i-1)*38,410,content)
    rows[i]:SetHeight(16)
    valueRows[i]=font("GameFontHighlightSmall",12,-(i-1)*38-17,400,content)
    valueRows[i]:SetHeight(16); valueRows[i]:SetTextColor(1,.82,.25)
end
local footer = font("GameFontHighlightSmall", 13,-280,430)
local goldFooter = font("GameFontHighlightSmall",13,-296,430)
goldFooter:SetTextColor(1,.82,.25)
local function button(text,x,width)
    local b=CreateFrame("Button",nil,panel,"UIPanelButtonTemplate")
    b:SetSize(width,23); b:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",x,10); b:SetText(text); return b
end
local skip, mark, reset = button("Skip",9,65),button("+1 / Other",78,110),button("Reset session",192,120)
local historyButton=button("Sessions",9,80)
historyButton:ClearAllPoints(); historyButton:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-113,-5)
local optionsButton=button("Options",9,74)
optionsButton:ClearAllPoints(); optionsButton:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-35,-5)
optionsButton:SetScript("OnClick",function() if ready then showOptions() end end)
local priceButton=button("Price: TSM",316,126)
-- Resize the frame itself; text size stays readable and the roster scrolls.
local function layout(self, width, height)
    local compact=width<460
    local controlsTop=compact and 61 or 33
    local function place(control,x,y)
        control:ClearAllPoints(); control:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",x,y)
    end
    place(skip,9,compact and 38 or 10)
    place(mark,78,compact and 38 or 10)
    place(reset,compact and 9 or 192,10)
    place(priceButton,compact and 133 or 316,10)
    heading:SetWidth(width-220); heading:SetText(compact and "SKINNING" or "SKINNING ROTATION"); turn:SetWidth(width-30); sub:SetWidth(width-30); corpseNotice:SetWidth(width-26)
    footer:ClearAllPoints(); footer:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",13,controlsTop+25)
    footer:SetWidth(width-26); footer:SetHeight(16)
    goldFooter:ClearAllPoints(); goldFooter:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",13,controlsTop+8)
    goldFooter:SetWidth(width-26); goldFooter:SetHeight(16)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT",panel,"TOPLEFT",10,-112)
    scroll:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-30,controlsTop+44)
    content:SetWidth(width-46)
    for i,row in ipairs(rows) do row:SetWidth(width-50); valueRows[i]:SetWidth(width-60) end
    -- A smaller viewport must not retain a scroll offset beyond its content.
    local offset=scroll:GetVerticalScroll() or 0
    local limit=math.max(0,(content:GetHeight() or 1)-math.max(1,height-112-controlsTop-44))
    if offset>limit then scroll:SetVerticalScroll(limit) end
    if db then db.size={width=width,height=height} end
end
panel:SetScript("OnSizeChanged",layout)
layout(panel,460,340)
local grip=CreateFrame("Button","SkinningRotationResizeGrip",panel)
grip:SetSize(16,16); grip:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",0,0)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
local function stopSizing()
    panel:StopMovingOrSizing()
    if db then
        db.size={width=panel:GetWidth(),height=panel:GetHeight()}
        local p,_,rp,x,y=panel:GetPoint(); db.pos={p,rp,x,y}
    end
end
grip:SetScript("OnMouseDown",function(_,mouseButton)
    if mouseButton=="LeftButton" then panel:StartSizing("BOTTOMRIGHT") end
end)
grip:SetScript("OnMouseUp",stopSizing)
panel:SetScript("OnHide",stopSizing)
local minimapButton
local function positionMinimapButton()
    if not minimapButton or not db then return end
    local angle=math.rad(db.minimap.angle)
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER",Minimap,"CENTER",
        math.cos(angle)*(Minimap:GetWidth()/2+10),math.sin(angle)*(Minimap:GetHeight()/2+10))
end
local function createMinimapButton()
    if not Minimap then return end
    local saved=type(db.minimap)=="table" and db.minimap or {}
    db.minimap=saved
    local angle=tonumber(saved.angle)
    saved.angle=(angle and angle==angle and math.abs(angle)<1e6) and angle%360 or 225
    minimapButton=CreateFrame("Button","SkinningRotationMinimapButton",Minimap)
    minimapButton:SetSize(32,32); minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFrameLevel(Minimap:GetFrameLevel()+8)
    minimapButton:RegisterForClicks("LeftButtonUp","RightButtonUp")
    minimapButton:RegisterForDrag("LeftButton")
    local icon=minimapButton:CreateTexture(nil,"BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Pelt_Wolf_01")
    icon:SetSize(20,20); icon:SetPoint("CENTER",0,0)
    local border=minimapButton:CreateTexture(nil,"OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54,54); border:SetPoint("TOPLEFT",0,0)
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    minimapButton:SetScript("OnClick",function(_,mouseButton)
        if mouseButton=="RightButton" then panel:SetSize(460,340)
        else db.hidden=not db.hidden; panel:SetShown(not db.hidden) end
    end)
    minimapButton:SetScript("OnDragStart",function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate",function()
            local x,y=GetCursorPosition(); local cx,cy=Minimap:GetCenter()
            local scale=Minimap:GetEffectiveScale()
            db.minimap.angle=math.deg(math.atan2(y/scale-cy,x/scale-cx))%360
            positionMinimapButton()
        end)
    end)
    minimapButton:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
    minimapButton:SetScript("OnHide",function(self) self:SetScript("OnUpdate",nil) end)
    minimapButton:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:AddLine("Skinning Rotation")
        GameTooltip:AddLine("Left-click: show / hide window",1,1,1)
        GameTooltip:AddLine("Drag: move icon around minimap",1,1,1)
        GameTooltip:AddLine("Right-click: reset window size",1,1,1)
        GameTooltip:Show()
    end)
    minimapButton:SetScript("OnLeave",function() GameTooltip:Hide() end)
    positionMinimapButton(); minimapButton:SetShown(not saved.hidden)
end
local function msg(s) print("|cff8ac6ffSkinning Rotation:|r "..s) end
local function secret(v)
    if type(issecretvalue)~="function" then return false end
    local ok, value=pcall(issecretvalue,v)
    return not ok or value==true
end
local function safeNumber(value)
    return not secret(value) and type(value)=="number" and value==value and value>=0 and value<1e15
end
local function cash(value)
    return string.format("%dg %02ds %02dc",math.floor(value/10000),math.floor(value/100)%100,value%100)
end
local function professionStatus()
    if db and db.skinOverride~=nil then return db.skinOverride and 1 or 0 end
    if type(GetProfessions)~="function" or type(GetProfessionInfo)~="function" then return -1 end
    local function read()
        local slots={GetProfessions()}
        for i=1,10 do
            if secret(slots[i]) then return -1 end
            if slots[i] then
                local _,_,_,_,_,_,id=GetProfessionInfo(slots[i])
                if secret(id) then return -1 end
                if id==393 then return 1 end
            end
        end
        return 0
    end
    local ok,result=pcall(read)
    return ok and result or -1
end
local function nameKey(n,r)
    if secret(n) or secret(r) or type(n)~="string" or n=="" then return nil end
    local a,b=n:match("^([^%-]+)%-(.+)$")
    if a then n,r=a,b end
    r=(r and r~="" and r or realm or ""):gsub("%s+","")
    return (n.."-"..r):lower()
end
local function unitKey(unit)
    local n,r=UnitFullName(unit)
    if secret(n) or secret(r) then return nil end
    if type(RegionalUniqueNamesEnabled)=="function" and RegionalUniqueNamesEnabled() and type(UnitNameUnmodified)=="function" then
        local first,last=UnitNameUnmodified(unit)
        if not secret(first) and not secret(last) and type(first)=="string" and first~="" then
            n=first..(type(last)=="string" and last~="" and " "..last or "")
            r=""
        end
    end
    return nameKey(n,r),n
end
local function short(key) return key and (key:match("^([^%-]+)") or key) or "?" end
-- Group packets come from server-authenticated group members. Forever may
-- report the physical realm in one API and the character realm in another.
-- Prefer exact matches; use an unambiguous short name for group packets only.
local function groupSenderKey(sender)
    if secret(sender) or type(sender)~="string" then return nil end
    -- Forever sends "Character Realm" on CHAT_MSG_ADDON, whereas
    -- UnitFullName returns Character and Realm as separate values.
    sender=sender:match("^%s*(.-)%s*$")
    local exact=nameKey(sender)
    if exact and roster[exact] then return exact end
    local n,r=sender:match("^([^%s%-]+)%s+(.+)$")
    local k=nameKey(n or sender,r)
    if k and roster[k] then return k end
    if not k then return nil end
    local wanted=short(k)
    local match
    for candidate in pairs(roster) do
        if short(candidate)==wanted then
            if match then return nil end
            match=candidate
        end
    end
    return match
end
local function label(key)
    return (roster[key] and roster[key].name) or (peers[key] and peers[key].name) or short(key)
end
local function channel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
end
local function describe(value)
    if secret(value) then return "secret" end
    return tostring(value)
end
local function queryFlag(fn)
    if type(fn)~="function" then return nil,"missing" end
    local ok,result=pcall(fn)
    if not ok then return nil,"error" end
    if secret(result) then return nil,"secret" end
    if type(result)~="boolean" then return nil,"non-boolean" end
    return result,tostring(result)
end
local function knownForeverClient()
    if type(GetBuildInfo)~="function" then clientLabel="unknown"; return false end
    local ok,version,_,_,interface=pcall(GetBuildInfo)
    if not ok or secret(version) or secret(interface) then clientLabel="unknown/restricted"; return false end
    clientLabel=describe(version).." / Interface "..describe(interface)
    return version=="1.60.1" and interface==16001
end
local function receiveLocked()
    if not C_ChatInfo then return true end
    local value,status=queryFlag(C_ChatInfo.InChatMessagingLockdown)
    return value==true or (value==nil and status~="missing")
end
local function locked()
    if not C_ChatInfo then commNote="chat API missing"; return true end
    if type(C_ChatInfo.SendAddonMessage)~="function" then commNote="send API missing"; return true end
    local lockdown,lockText=queryFlag(C_ChatInfo.InChatMessagingLockdown)
    local realmRestriction,realmText=queryFlag(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
    lockdownFlag,realmFlag=lockText,realmText
    local forever=knownForeverClient()
    if lockdown==true then commNote="active chat lockdown"; return true end
    if lockdown==nil and lockText~="missing" then commNote="lockdown query "..lockText; return true end
    if realmRestriction==nil and realmText~="missing" then commNote="realm query "..realmText; return true end
    -- On this exact Forever client, the realm-wide flag is reported true even
    -- when the supported SendAddonMessage API accepts messages. Active lockdown,
    -- unreadable flags and actual API rejections still stop sends.
    if realmRestriction==true and not (forever and lockdown==false) then
        commNote="realm reports outgoing restriction"; return true
    end
    if not prefixReady then commNote="addon prefix not registered"; return true end
    if sendRejected and GetTime()<retryAt then commNote="send rejected; waiting before retry"; return true end
    commNote=realmRestriction==true and "Forever realm flag recorded; API result decides" or "ready"
    return false
end
local function sendPacket(payload,ch)
    if locked() or GetTime()<retryAt then return false end
    if type(C_ChatInfo.SendAddonMessage)~="function" then sendStatus="send API missing"; return false end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,PREFIX,payload,ch)
    if sendRejected and GetTime()<retryAt then return false end -- synchronous blocked-action event
    if ok and not secret(result) and (result==0 or result==true) then
        sendRejected=false; retryAt=0; sendStatus="API accepted ("..describe(result)..") via "..ch
        return true
    end
    sendRejected=true; retryAt=GetTime()+((ok and not secret(result) and result==3) and 2 or 15)
    sendStatus=(ok and "API rejected: " or "send error: ")..describe(result)
    return false
end
local function refreshRoster()
    local wasGrouped=grouped
    local fresh, incomplete = {}, false
    if me then fresh[me]={name=db.display,online=true,unit="player"} end
    local n = GetNumGroupMembers()
    local raid=IsInRaid()
    local partyCount=GetNumSubgroupMembers and GetNumSubgroupMembers() or math.max(0,n-1)
    for i=1,(raid and n or partyCount) do
        local u=(raid and "raid" or "party")..i
        if UnitExists(u) then
            local key, display=unitKey(u)
            if key then fresh[key]={name=display,online=not UnitIsConnected or UnitIsConnected(u),unit=u} else incomplete=true end
        end
    end
    -- Keep known roster during restricted identity periods; never inspect secret names.
    if incomplete then
        -- Preserve known identities while the game restricts name access.
        for k,v in pairs(fresh) do roster[k]=v end
        return
    end
    local inGroup=channel()~=nil
    local overlap=false
    for k in pairs(fresh) do if k~=me and db.sessionMembers and db.sessionMembers[k] then overlap=true end end
    if inGroup and (not db.groupActive or not overlap) then
        db.auto={epoch=0,turns=0,skins=0}
        db.manual.turns=0; db.manual.skins=0; db.manual.otherTurns=0; db.manual.otherSkins=0
        valuation:Reset(); corpses:Reset(); peers={}; packetSequence=0
        db.sessionStarted=GetServerTime()
    end
    db.groupActive=inGroup; grouped=inGroup
    if inGroup then
        db.sessionMembers={}
        for k in pairs(fresh) do if k~=me then db.sessionMembers[k]=true end end
    end
    roster=fresh
    if not inGroup and wasGrouped then corpses:Reset() end
    for k in pairs(peers) do if not roster[k] then peers[k]=nil end end
end
-- A remote success event is not the only evidence of a profession. Readable
-- cast starts and cast bars can confirm Skinning even if success is not sent.
-- Starts/polls never count completed skins, infer value or enter auto rotation.
local function observedMember(unit)
    if secret(unit) or type(unit)~="string" then return nil end
    local ok,key=pcall(unitKey,unit)
    if ok and key and key~=me and roster[key] and roster[key].online then return key end
end
local function confirmSkinner(key,source)
    if not db.knownSkinners[key] then
        db.knownSkinners[key]=true
        discovery.found=discovery.found+1
    end
    discovery.last=source
end
local function localizedSkinning(name)
    if type(name)~="string" or name=="" then return false end
    local fn=C_Spell and C_Spell.GetSpellName or GetSpellInfo
    if type(fn)~="function" then return false end
    local ok,expected=pcall(fn,8613)
    return ok and not secret(expected) and type(expected)=="string" and expected~="" and name==expected
end
local function scanCast(unit,key,fn,spellIndex,source)
    if type(fn)~="function" then return false end
    local result={pcall(fn,unit)}
    if not result[1] then discovery.unreadable=discovery.unreadable+1; return false end
    local name,id=result[2],result[spellIndex+1]
    if secret(name) or secret(id) then discovery.unreadable=discovery.unreadable+1; return false end
    if (type(id)=="number" and SKIN[id]) or localizedSkinning(name) then
        confirmSkinner(key,source); return true
    end
    return false
end
local function scanSkinner(unit)
    local key=observedMember(unit)
    if not key then return end
    discovery.polls=discovery.polls+1
    return scanCast(unit,key,UnitCastingInfo,9,"cast bar")
        or scanCast(unit,key,UnitChannelInfo,8,"channel bar")
end
local function scanGroupSkinners()
    for key,member in pairs(roster) do
        local peer=peers[key]
        if key~=me and member.online and member.unit and not db.knownSkinners[key]
            and not (peer and peer.skin==1) then scanSkinner(member.unit) end
    end
end
local function observeSpell(event,unit,guid,id)
    local key=observedMember(unit)
    if not key then return end
    discovery.events=discovery.events+1
    if secret(id) then discovery.unreadable=discovery.unreadable+1; return end
    if type(id)=="number" and SKIN[id] then
        confirmSkinner(key,event)
        if event=="UNIT_SPELLCAST_SUCCEEDED" and not secret(guid) and type(guid)=="string" then
            history:Observe(key,guid)
        end
        return true
    elseif event~="UNIT_SPELLCAST_SUCCEEDED" then
        return scanSkinner(unit)
    end
end
local function localState() return db.mode=="manual" and db.manual or db.auto end
local function eligible()
    local list={}
    if db.paused and db.mode=="manual" then return list end
    local s=localState()
    if not db.paused and (db.mode=="manual" or skinState==1) then list[1]={key=me,name=db.display,turns=s.turns,skins=s.skins} end
    if db.mode=="manual" then
        local m=db.manual
        if m.partner and m.partner~=me then list[#list+1]={key=m.partner,name=m.partnerName,turns=m.otherTurns,skins=m.otherSkins} end
    else
        local now=GetTime()
        for k,p in pairs(peers) do
            if roster[k] and roster[k].online and p.active and p.skin==1 and p.epoch==db.auto.epoch then
                list[#list+1]={key=k,name=label(k),turns=p.turns,skins=p.skins}
            end
        end
    end
    -- Fewest consumed turns first; stable tie-break by full character name.
    table.sort(list,function(a,b) if a.turns~=b.turns then return a.turns<b.turns end return a.key<b.key end)
    return list
end
local historyPanel=CreateFrame("Frame","SkinningRotationHistoryFrame",UIParent,"BackdropTemplate")
historyPanel:SetSize(620,420); historyPanel:SetPoint("CENTER"); historyPanel:SetClampedToScreen(true)
historyPanel:SetMovable(true); historyPanel:EnableMouse(true); historyPanel:RegisterForDrag("LeftButton")
historyPanel:SetScript("OnDragStart",function(f) f:StartMoving() end)
historyPanel:SetScript("OnDragStop",function(f) f:StopMovingOrSizing() end)
historyPanel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8"}); historyPanel:SetBackdropColor(.04,.06,.09,.98)
local hc=CreateFrame("Button",nil,historyPanel,"UIPanelCloseButton"); hc:SetPoint("TOPRIGHT"); hc:SetScript("OnClick",function() historyPanel:Hide() end)
local hs=CreateFrame("ScrollFrame",nil,historyPanel,"UIPanelScrollFrameTemplate")
hs:SetPoint("TOPLEFT",16,-35); hs:SetPoint("BOTTOMRIGHT",-35,54)
local ht=CreateFrame("Frame",nil,hs); ht:SetSize(560,1); hs:SetScrollChild(ht)
local hf=ht:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall"); hf:SetPoint("TOPLEFT"); hf:SetWidth(550); hf:SetJustifyH("LEFT")
historyPanel:Hide()
local function showHistory()
    local lines={"SKINNING SESSIONS - your own skins and material value", "Use New evening below to start fresh (previous runs stay saved)", ""}
    local function summary(r)
        local value,missing=history:Value(r,valuation)
        lines[#lines+1]=r.name.." | "..r.skins.." skins | "..cash(value)..(missing>0 and " + ? ("..missing.." unpriced)" or "")
        for key,n in pairs(r.observed) do lines[#lines+1]="  "..label(key)..": "..n.." observed casts; value unknown" end
    end
    summary(history.db.evening)
    for i=#history.db.runs,1,-1 do local r=history.db.runs[i]
        lines[#lines+1]=""; lines[#lines+1]="#"..r.id.." | "..(date and date("%m/%d %H:%M",r.started) or tostring(r.started)); summary(r)
    end
    hf:SetText(table.concat(lines,"\n")); ht:SetHeight(math.max(1,#lines*17)); hf:SetHeight(#lines*17)
    historyPanel:Show()
end
historyButton:SetScript("OnClick",showHistory)
local eveningButton=CreateFrame("Button",nil,historyPanel,"UIPanelButtonTemplate")
eveningButton:SetSize(150,25); eveningButton:SetPoint("BOTTOMLEFT",historyPanel,"BOTTOMLEFT",16,14)
eveningButton:SetText("New evening")
StaticPopupDialogs["SKINNING_ROTATION_EVENING"]={
    text="Start a new personal evening? Previous dungeon and raid visits stay saved.",
    button1="Start",button2="Cancel",
    OnAccept=function() history:NewEvening(); history:Location(); showHistory() end,
    timeout=0,whileDead=true,hideOnEscape=true}
eveningButton:SetScript("OnClick",function() StaticPopup_Show("SKINNING_ROTATION_EVENING") end)
local function draw()
    if not ready then return end
    local list=eligible(); local nextPlayer=list[1]
    local stale=false
    for k,p in pairs(peers) do
        if roster[k] and roster[k].online and p.active and p.skin==1 and GetTime()-p.seen>=18 then stale=true end
    end
    local waiting=db.mode=="auto" and channel() and (db.auto.epoch==0 or locked() or stale)
    local following=nextPlayer
    if list[2] and (nextPlayer.turns+1>list[2].turns or (nextPlayer.turns+1==list[2].turns and nextPlayer.key>list[2].key)) then following=list[2] end
    local status, detail, r,g,b
    if db.paused then status,detail,r,g,b="PAUSED","Resume participation in Options",.35,.35,.39
    elseif waiting then
        status=locked() and "SYNC BLOCKED" or (stale and "STALE SYNC - WAIT" or "SYNCING SESSION")
        detail=locked() and "Select a manual partner in Options if needed"
            or (stale and "Confirmed skinner sync is stale; wait for replies"
            or "Waiting for addon replies; unconfirmed players are hidden")
        r,g,b=.53,.36,.10
    elseif db.mode=="manual" and #list<2 then status,detail,r,g,b="SET A PARTNER","Choose a partner in Options > Rotation",.53,.36,.10
    elseif nextPlayer and nextPlayer.key==me then status,detail,r,g,b="YOUR TURN",(#list>1 and "Next: "..following.name or "Solo tracking"),.12,.43,.25
    elseif nextPlayer then status,detail,r,g,b="WAIT - "..nextPlayer.name,"Next: "..(following and following.name or "?"),.52,.17,.19
    else status,detail,r,g,b="WAITING","",.35,.35,.39 end
    band:SetColorTexture(r,g,b,.85); turn:SetText(status); turn:SetTextColor(1,1,1); sub:SetText(detail)
    local observation,observer=corpses:Current(function(key)
        local p=peers[key]
        return db.mode=="auto" and roster[key] and roster[key].online and p and p.active
            and p.epoch==db.auto.epoch and GetTime()-p.seen<18 and not locked()
    end)
    if observation and db.corpseAlerts and not db.paused and skinState==1 then
        local ownTurn=not waiting and nextPlayer and nextPlayer.key==me
        local title=waiting and "CORPSE SEEN - WAIT FOR SYNC"
            or (ownTurn and "UNSKINNED CORPSE - YOUR TURN"
            or (nextPlayer and "CORPSE SEEN - "..nextPlayer.name.."'S TURN" or "CORPSE SEEN - NO ACTIVE SKINNER"))
        corpseNotice:SetText(ownTurn and "Skinnable corpse spotted - YOUR TURN!" or "Skinnable corpse spotted")
        corpseTitle:SetText(title)
        corpseDetail:SetText(observer=="self" and "Detected here; skin manually when ready" or "Recently reported by "..label(observer))
        corpseAlert:Show()
        local ok,dead=true,false
        if type(UnitIsDeadOrGhost)=="function" then ok,dead=pcall(UnitIsDeadOrGhost,"player") end
        if ownTurn and ok and not secret(dead) and not dead then corpses:Sound(observation.guid) end
    else
        corpseNotice:SetText(db.corpseAlerts and "Corpses: watching readable tooltips" or "Corpse alerts: off")
        corpseAlert:Hide()
    end
    local total=0
    for _,p in ipairs(list) do total=total+p.skins end
    local keys={}
    for k,member in pairs(roster) do
        local p=peers[k]
        -- Only confirmed online skinners belong in the automatic display.
        -- Keep stale confirmed skinners visible so a lost sync is not hidden.
        if member.online and ((k==me and skinState==1)
            or (k~=me and p and p.skin==1 and p.epoch==db.auto.epoch)
            or (k~=me and db.knownSkinners and db.knownSkinners[k])) then keys[#keys+1]=k end
    end
    -- Explicit manual selection remains the two-person fallback.
    if db.mode=="manual" and db.manual.partner and roster[db.manual.partner] then
        local found=false; for _,k in ipairs(keys) do if k==db.manual.partner then found=true end end
        if not found then keys[#keys+1]=db.manual.partner end
    end
    if db.mode=="manual" and db.manual.partner and not roster[db.manual.partner] then keys[#keys+1]=db.manual.partner end
    table.sort(keys)
    local totalGold,reporters,totalMissing=0,0,0
    for i,k in ipairs(keys) do
        local own=k==me
        local p=own and {skin=skinState,skins=localState().skins,value=valuation.total,missing=valuation.missing,source=valuation:SourceLabel(),seen=GetTime(),active=not db.paused} or peers[k]
        local prefix=(nextPlayer and nextPlayer.key==k) and "> " or "  "
        local info, valueInfo="addon ? / Skinning ?", "Skin value: unknown"
        if p then
            local fresh=own or GetTime()-p.seen<18
            local skill=p.skin==1 and "Skinning" or (p.skin==0 and "no Skinning" or "Skinning ?")
            info="addon "..(fresh and "yes" or "stale").." / "..skill
                ..(not p.active and " (paused)" or "")
            valueInfo=p.skins.." skins | Value "..cash(p.value or 0)..((p.missing or 0)>0 and " + ?" or "").." ["..(p.source or "?").."]"
            if fresh then totalGold=totalGold+(p.value or 0); reporters=reporters+1; totalMissing=totalMissing+(p.missing or 0) end
        end
        if db.knownSkinners and db.knownSkinners[k] and not (p and p.skin==1) then
            info=p and "Skinning observed/marked; addon profession unconfirmed" or "Skinning confirmed/marked; addon unconfirmed"
            valueInfo=(history.db.evening.observed[k] or 0).." observed casts (incomplete) | Value unknown"
        end
        if roster[k] and roster[k].online==false then info="offline / "..info end
        rows[i]:SetText(prefix..label(k)..(own and " (you)" or "").."  "..info)
        valueRows[i]:SetText(valueInfo)
    end
    for i=#keys+1,40 do rows[i]:SetText(""); valueRows[i]:SetText("") end
    content:SetHeight(math.max(1,#keys*38))
    footer:SetText((db.mode=="manual" and "MANUAL" or "AUTO").." | "..#list.." skinners | "..total.." skins")
    goldFooter:SetText("Skin value: "..cash(totalGold)..(totalMissing>0 and " + ? ("..totalMissing.." unpriced)" or "").." | "..reporters.."/"..#keys.." reporting")
    priceButton:SetText("Price: "..(valuation.db.source=="tsm" and "TSM" or "Auctionator"))
    skip:SetEnabled(not db.paused and not waiting and nextPlayer~=nil)
    mark:SetEnabled(not db.paused)
    mark:SetText(db.mode=="manual" and "Partner +1" or "My skin +1")
end
local function send()
    if not ready then return end
    local ch=channel()
    if not ch or not C_ChatInfo or locked() then
        if not (sendRejected and GetTime()<retryAt) then sendStatus=locked() and commNote or "no group/API" end
        return
    end
    local s=db.auto
    local active=(db.mode=="auto" and not db.paused) and 1 or 0
    packetSequence=(db.packetSequence or 0)+1
    db.packetSequence=packetSequence
    local payload=string.format("S|%.0f|%d|%d|%d|%d|%.0f|%d|%d|%s|%s",s.epoch,s.turns,s.skins,active,skinState,valuation.total,valuation.missing,packetSequence,valuation.db.source,valuation.db.tsmSource)
    sendPacket(payload,ch)
end
local function sendCorpse()
    if not ready or db.mode~="auto" or db.paused or db.auto.epoch==0 or not channel() or locked()
        or not C_ChatInfo or type(C_ChatInfo.SendAddonMessage)~="function" then return end
    local guid=corpses:Report()
    if guid then sendPacket("C|"..string.format("%.0f",db.auto.epoch).."|"..guid,channel()) end
end
local function accept(epoch,resetGold)
    db.auto.epoch=epoch; db.auto.turns=0; db.auto.skins=0; peers={}
    corpses:Reset()
    if resetGold then valuation:Reset() end
end
updateProfession=function() skinState=professionStatus() end
local function addOwn(recorded)
    if not ready or db.paused then return end
    if db.mode=="auto" and skinState~=1 then msg("Skinning is not confirmed. Check Options > Rotation > My Skinning profession."); return end
    
    corpses:AfterSkin()
    if not recorded then history:Skin() end
    local s=localState(); s.skins=s.skins+1; s.turns=s.turns+1
    if db.mode=="auto" then send() end; draw()
end
local function addOther()
    if db.paused or db.mode~="manual" or not db.manual.partner then return end
    corpses:AfterSkin()
    local m=db.manual; m.otherSkins=m.otherSkins+1; m.otherTurns=m.otherTurns+1; draw()
end
local function skipTurn()
    local first=eligible()[1]
    if not first or db.paused then return end
    if db.mode=="auto" then
        if first.key~=me then msg("Only the player whose turn it is can skip in auto mode."); return end
        if channel() and (locked() or #eligible()<2) then msg("Sync unavailable; use manual mode."); return end
        db.auto.turns=db.auto.turns+1; send()
    elseif first.key==me then db.manual.turns=db.manual.turns+1
    else db.manual.otherTurns=db.manual.otherTurns+1 end
    draw()
end
local function resetCounts()
    if db.mode=="manual" then
        local m=db.manual; m.turns=0; m.skins=0; m.otherTurns=0; m.otherSkins=0
    else
        local epoch=math.max(db.auto.epoch+1,GetServerTime()*1000+math.random(0,999))
        accept(epoch,true); send()
    end
    valuation:Reset()
    corpses:Reset()
    draw(); msg("Rotation and skin-value session reset.")
end
local function manual(name)
    name=name:match("^%s*(.-)%s*$")
    local k=nameKey(name)
    if not k or k==me then msg("Usage: /sr manual PartnerName (not your own name)"); return end
    if db.manual.partner~=k then db.manual={partner=k,partnerName=name,turns=0,skins=0,otherTurns=0,otherSkins=0} end
    db.mode="manual"; db.paused=false; send(); draw(); msg("Manual mode. Click Partner +1 after their successful skin.")
end
local options
showOptions=function()
    if not ready then return end
    if not options then
        options=SkinningOptions.New({
            read=function()
                return {corpseSound=db.corpseSound,corpseAlerts=db.corpseAlerts,
                    corpseGlow=db.corpseGlow,hideCorpseCombat=db.hideCorpseCombat,
                    minimapShown=not (db.minimap and db.minimap.hidden),paused=db.paused,
                    source=valuation.db.source,tsmSource=valuation.db.tsmSource,
                    mode=db.mode,partner=db.manual.partnerName or "",
                    skin=db.skinOverride==nil and "auto" or (db.skinOverride and "yes" or "no"),
                    width=math.floor(panel:GetWidth()+.5),height=math.floor(panel:GetHeight()+.5),
                    resetPosition=false}
            end,
            save=function(values)
                local v,reason=SkinningOptions.Validate(values,me,nameKey)
                if not v then return false,reason end
                -- Validate the complete draft before changing any saved state.
                if v.mode=="manual" and db.manual.partner~=v.partnerKey then
                    db.manual={partner=v.partnerKey,partnerName=v.partner,
                        turns=0,skins=0,otherTurns=0,otherSkins=0}
                end
                db.mode=v.mode; db.paused=v.paused
                if v.skin=="auto" then db.skinOverride=nil else db.skinOverride=v.skin=="yes" end
                for _,key in ipairs({"corpseSound","corpseAlerts","corpseGlow","hideCorpseCombat"}) do db[key]=v[key] end
                db.minimap=type(db.minimap)=="table" and db.minimap or {}
                db.minimap.hidden=not v.minimapShown
                if minimapButton then minimapButton:SetShown(v.minimapShown) end
                valuation.db.source=v.source; valuation.db.tsmSource=v.tsmSource; valuation:Revalue()
                panel:SetSize(v.width,v.height)
                if v.resetPosition then
                    panel:ClearAllPoints(); panel:SetPoint("CENTER",UIParent,"CENTER",300,100); db.pos=nil
                end
                updateProfession()
                if db.mode=="auto" then refreshRoster() end
                corpses:Clear(); corpses:Scan(); send(); draw()
                msg("Settings saved."); return true
            end,
            sync=function() SlashCmdList.SKINNINGROTATION("sync") end,
            diagnostics=function() SlashCmdList.SKINNINGROTATION("comm") end
        })
    end
    options:Show()
end
skip:SetScript("OnClick",skipTurn)
mark:SetScript("OnClick",function() if db.mode=="manual" then addOther() else addOwn() end end)
StaticPopupDialogs["SKINNING_ROTATION_RESET"]={text="Reset Skinning Rotation counters? In auto mode this resets the group's rotation and skin-value counters too.",button1="Reset",button2="Cancel",OnAccept=resetCounts,timeout=0,whileDead=true,hideOnEscape=true}
reset:SetScript("OnClick",function() StaticPopup_Show("SKINNING_ROTATION_RESET") end)
SLASH_SKINNINGROTATION1="/sr"; SLASH_SKINNINGROTATION2="/skinningrotation"
SlashCmdList.SKINNINGROTATION=function(input)
    if not ready then return end
    local cmd,arg=input:match("^%s*(%S*)%s*(.-)%s*$"); cmd=cmd:lower()
    if cmd=="" or cmd=="show" then db.hidden=false; panel:Show()
    elseif cmd=="options" then showOptions()
    elseif cmd=="sessions" then showHistory()
    elseif cmd=="evening" and arg=="new" then history:NewEvening(); history:Location(); showHistory()
    elseif cmd=="skinner" then
        local key=nameKey(arg)
        if key and roster[key] and key~=me then db.knownSkinners[key]=true; draw()
        else msg("/sr skinner NAME: select a current group member") end
    elseif cmd=="unskinner" then
        local key=nameKey(arg); if key then db.knownSkinners[key]=nil; draw() end
    elseif cmd=="glow" or cmd=="hidecombat" then
        if arg~="on" and arg~="off" then msg("/sr "..cmd.." on/off"); return end
        if cmd=="glow" then db.corpseGlow=arg=="on" else db.hideCorpseCombat=arg=="on" end
        corpses:Scan(); draw()
    elseif cmd=="hide" then db.hidden=true; panel:Hide()
    elseif cmd=="alerts" or cmd=="sound" then
        arg=arg:lower()
        if arg~="on" and arg~="off" then msg("/sr "..cmd.." on or /sr "..cmd.." off"); return end
        if cmd=="alerts" then db.corpseAlerts=arg=="on"; corpses:Clear()
        else db.corpseSound=arg=="on" end
        draw(); msg(cmd..": "..arg)
    elseif cmd=="corpse" then
        corpses:Scan(); draw(); sendCorpse()
        msg("Corpse detection: "..corpses.note.."; alerts="..tostring(db.corpseAlerts).."; sound="..tostring(db.corpseSound))
    elseif cmd=="minimap" then
        if not minimapButton then return end
        arg=arg:lower()
        if arg=="show" then db.minimap.hidden=false
        elseif arg=="hide" then db.minimap.hidden=true
        elseif arg=="" then db.minimap.hidden=not db.minimap.hidden
        else msg("/sr minimap show or /sr minimap hide"); return end
        minimapButton:SetShown(not db.minimap.hidden)
    elseif cmd=="manual" then manual(arg)
    elseif cmd=="auto" then db.mode="auto"; db.paused=false; refreshRoster(); send(); draw()
    elseif cmd=="skip" then skipTurn()
    elseif cmd=="mark" then addOwn()
    elseif cmd=="other" then addOther()
    elseif cmd=="reset" then StaticPopup_Show("SKINNING_ROTATION_RESET")
    elseif cmd=="pause" then db.paused=true; send(); draw()
    elseif cmd=="resume" then db.paused=false; send(); draw()
    elseif cmd=="skin" then
        if arg=="yes" then db.skinOverride=true elseif arg=="no" then db.skinOverride=false elseif arg=="auto" then db.skinOverride=nil else msg("/sr skin yes, no, auto"); return end
        updateProfession(); send(); draw()
    elseif cmd=="price" then
        if not valuation:SetSource(arg:lower()) then msg("/sr price tsm or /sr price auctionator"); return end
        send(); draw(); msg("Price source: "..valuation:SourceLabel())
    elseif cmd=="tsm" then
        if #arg==0 or #arg>64 or arg:find("[|%c]") then msg("/sr tsm dbmarket (max 64 characters, no pipes)"); return end
        valuation.db.tsmSource=arg:lower(); valuation:Revalue(); send(); draw()
    elseif cmd=="gold" or cmd=="value" then
        valuation:Revalue()
        msg("Skinning loot value: "..cash(valuation.total).."; unpriced units: "..valuation.missing.."; source: "..valuation:SourceLabel())
    elseif cmd=="sync" then refreshRoster(); updateProfession(); valuation:Revalue(); send(); draw()
    elseif cmd=="debug" or cmd=="comm" then
        refreshRoster()
        local names={}; for k in pairs(roster) do names[#names+1]=k end; table.sort(names)
        msg("v1.5.1; mode="..db.mode.."; paused="..tostring(not not db.paused).."; channel="..tostring(channel()).."; locked="..tostring(locked()))
        msg("Client="..clientLabel.."; lockdown="..lockdownFlag.."; realmflag="..realmFlag.."; "..commNote)
        msg("Realm="..tostring(realm).."; API realm="..tostring(apiRealm).."; group="..table.concat(names,", "))
        msg("Prefix="..prefixStatus.."; last send="..sendStatus.."; RX="..rxCount.."; accepted="..acceptedCount)
        msg("Last RX="..lastReceive.."; last spell="..tostring(lastSpell))
        msg("Price="..valuation:SourceLabel().."; unpriced="..valuation.missing.."; loot="..(valuation.note or "none"))
        msg("Corpse detection: "..corpses.note)
        msg("Skinner discovery: events="..discovery.events.."; polls="..discovery.polls.."; found="..discovery.found.."; unreadable="..discovery.unreadable.."; last="..discovery.last)
    elseif cmd=="home" then panel:SetSize(460,340); panel:ClearAllPoints(); panel:SetPoint("CENTER",UIParent,"CENTER",300,100); db.pos=nil; db.hidden=false; panel:Show()
    else msg("/sr options, sessions, evening new, skinner NAME, unskinner NAME, glow on/off, hidecombat on/off, show, hide, minimap show/hide, alerts on/off, sound on/off, corpse, manual NAME, auto, skip, mark, other, reset, pause, resume, sync, skin yes/no/auto, price tsm/auctionator, tsm dbmarket, value, debug, home") end
end
priceButton:SetScript("OnClick",function()
    valuation:SetSource(valuation.db.source=="tsm" and "auctionator" or "tsm"); send(); draw()
end)
local events=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","GROUP_ROSTER_UPDATE","CHAT_MSG_ADDON","PLAYER_REGEN_ENABLED","UNIT_SPELLCAST_SUCCEEDED","SKILL_LINES_CHANGED","UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_START","UNIT_SPELLCAST_CHANNEL_START","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED","LOOT_READY","LOOT_OPENED","LOOT_CLOSED","CHAT_MSG_LOOT","UPDATE_MOUSEOVER_UNIT","PLAYER_TARGET_CHANGED","NAME_PLATE_UNIT_ADDED","NAME_PLATE_UNIT_REMOVED","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"}) do pcall(events.RegisterEvent,events,e) end
events:SetScript("OnEvent",function(_,event,...)
    if event=="PLAYER_LOGIN" then
        if SkinningRotationDB~=nil and type(SkinningRotationDB)~="table" then msg("Unknown saved settings; left unchanged."); return end
        SkinningRotationDB=SkinningRotationDB or {}; db=SkinningRotationDB
        db.auto=db.auto or {epoch=0,turns=0,skins=0}
        valuation=SkinningValue.New(db)
        corpses=SkinningCorpses.New(db)
        history=SkinningHistory.New(db); db.knownSkinners=db.knownSkinners or {}
        valuation.onLoot=function(link,q) history:Loot(link,q) end
        history:Location()
        db.manual=db.manual or {turns=0,skins=0,otherTurns=0,otherSkins=0}
        db.mode=db.mode=="manual" and "manual" or "auto"
        apiRealm=type(GetNormalizedRealmName)=="function" and GetNormalizedRealmName() or ""
        if secret(apiRealm) then apiRealm="" end
        local n,r=UnitFullName("player")
        realm=(not secret(r) and type(r)=="string" and r~="") and r or apiRealm
        -- Regional names are unique within the region; this is an internal key scope, not a realm name.
        if type(RegionalUniqueNamesEnabled)=="function" then
            local ok,value=pcall(RegionalUniqueNamesEnabled)
            if ok and not secret(value) and value==true then realm="regional" end
        end
        me,db.display=unitKey("player")
        if not me then msg("Cannot read character name. Try /reload outside combat."); return end
        if C_ChatInfo then
            local ok,result,enumResult=pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX)
            prefixStatus=ok and (describe(result)..(enumResult~=nil and "/"..describe(enumResult) or "")) or ("error: "..describe(result))
            prefixReady=ok and not secret(result) and (result==0 or result==1 or result==true)
        end
        local size=db.size
        local width=type(size)=="table" and tonumber(size.width) or 460
        local height=type(size)=="table" and tonumber(size.height) or 340
        if not width or width~=width then width=460 end
        if not height or height~=height then height=340 end
        panel:SetSize(math.max(340,math.min(1200,width)),math.max(240,math.min(900,height)))
        if db.pos then panel:ClearAllPoints(); panel:SetPoint(db.pos[1],UIParent,db.pos[2],db.pos[3],db.pos[4]) end
        createMinimapButton()
        ready=true; updateProfession(); refreshRoster(); draw(); if not db.hidden then panel:Show() end; send()
        C_Timer.NewTicker(4,function()
            refreshRoster(); updateProfession(); valuation:Revalue()
            if channel() and db.auto.epoch==0 then accept(GetServerTime()*1000+math.random(1,999),false) end
            send(); draw()
        end)
        C_Timer.NewTicker(.5,function() scanGroupSkinners(); corpses:Scan(); sendCorpse(); draw() end)
    elseif not ready then return
    else
        if event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
            local addon=...
            if not secret(addon) and addon=="SkinningRotation" then
                sendRejected=true; retryAt=GetTime()+30; sendStatus="Client blocked addon action; retry delayed"
            end
            return
        end
        if valuation:Event(event,true,...) then send(); draw() end
        if event=="PLAYER_ENTERING_WORLD" or event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_REGEN_ENABLED" then
        if event=="PLAYER_ENTERING_WORLD" then history:Location(); corpses:Reset() end
        refreshRoster(); scanGroupSkinners(); send(); draw()
    elseif event=="UPDATE_MOUSEOVER_UNIT" or event=="PLAYER_TARGET_CHANGED" or event=="NAME_PLATE_UNIT_ADDED" or event=="NAME_PLATE_UNIT_REMOVED" then
        scanSkinner(event=="UPDATE_MOUSEOVER_UNIT" and "mouseover" or (event=="PLAYER_TARGET_CHANGED" and "target" or ...))
        corpses:Scan(); sendCorpse(); draw()
    elseif event=="SKILL_LINES_CHANGED" then
        updateProfession(); send(); draw()
    elseif event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_CHANNEL_START" then
        if observeSpell(event,...) then draw() end
    elseif event=="UNIT_SPELLCAST_SUCCEEDED" then
        local unit,guid,id=...
        if secret(unit) then return end
        if unit~="player" then
            if observeSpell(event,unit,guid,id) then draw() end
            return
        end
        if secret(id) or type(id)~="number" then return end
        lastSpell=id
        if not SKIN[id] then return end
        if secret(guid) then guid=nil end
        if guid and guid==lastCast and GetTime()-lastCastAt<10 then return end
        lastCast=guid; lastCastAt=GetTime(); history:Skin(); addOwn(true)
    elseif event=="CHAT_MSG_ADDON" then
        local prefix,payload,ch,sender=...
        if secret(prefix) or secret(payload) or secret(ch) or secret(sender) then return end
        if prefix~=PREFIX or (ch~="PARTY" and ch~="RAID" and ch~="INSTANCE_CHAT") or type(payload)~="string" or #payload>255 then return end
        if receiveLocked() then return end
        rxCount=rxCount+1
        lastReceive=tostring(sender).." via "..tostring(ch)
        -- Refresh on incoming messages to avoid a stale roster at invite/login.
        refreshRoster()
        local key=groupSenderKey(sender)
        if not key or key==me or not roster[key] then
            lastReceive=lastReceive..(key==me and " (self)" or " (unmatched)"); return
        end
        local corpseEpoch,corpseGUID=payload:match("^C|(%d+)|([%w%-]+)$")
        if corpseEpoch then
            local p=peers[key]
            if db.mode=="auto" and tonumber(corpseEpoch)==db.auto.epoch and db.auto.epoch>0
                and roster[key].online and p and p.active and p.epoch==db.auto.epoch and GetTime()-p.seen<18
                and corpses:Receive(key,corpseGUID) then draw() end
            return
        end
        local epoch,turns,skins,active,skin,value,missing,seq,source,expression=payload:match("^S|(%d+)|(%d+)|(%d+)|([01])|(%-?%d+)|(%d+)|(%d+)|(%d+)|([a-z]+)|([^|]+)$")
        epoch,turns,skins,skin,value,missing,seq=tonumber(epoch),tonumber(turns),tonumber(skins),tonumber(skin),tonumber(value),tonumber(missing),tonumber(seq)
        if not safeNumber(value) or not safeNumber(missing) or not safeNumber(seq) or (skin~=-1 and skin~=0 and skin~=1) then return end
        if (source~="tsm" and source~="auctionator") or not expression or #expression>64 or expression:find("%c") then return end
        if not epoch or not turns or not skins or skins>turns or epoch>9007199254740991 or turns>10000000 then return end
        if epoch<db.auto.epoch then send(); return end
        if epoch>db.auto.epoch then
            local joining=db.auto.epoch==0
            local resetGold=not joining
            accept(epoch,resetGold)
            if joining then db.auto.turns=turns end
            send()
        end
        local old=peers[key]
        if old and old.epoch==epoch and (turns<old.turns or (seq<(old.seq or 0) and GetTime()-old.seen<18)) then return end
        if old and skins>old.skins then corpses:AfterSkin() end
        acceptedCount=acceptedCount+1
        lastReceive=lastReceive.." (accepted)"
        local first=not old
        peers[key]={epoch=epoch,turns=turns,skins=skins,active=active=="1",skin=skin,value=value,missing=missing,source=(source=="tsm" and "TSM:"..expression or "Auctionator"),seq=seq,seen=GetTime(),name=sender}
        if first then send() end
        draw()
        end
    end
end)


