-- Options UI only; validation and saving never perform gameplay actions.
SkinningOptions = {}
local function trim(value)
    return type(value)=="string" and value:match("^%s*(.-)%s*$") or ""
end
function SkinningOptions.Validate(values, ownKey, nameKey)
    local source=values.source
    if source~="tsm" and source~="auctionator" then return nil,"Choose TSM or Auctionator." end
    local expression=trim(values.tsmSource):lower()
    if expression=="" or #expression>64 or expression:find("[|%c]") then
        return nil,"TSM expression: enter 1-64 characters without pipes or control characters."
    end
    local width,height=tonumber(values.width),tonumber(values.height)
    if not width or width~=width or width<340 or width>1200 or width~=math.floor(width)
        or not height or height~=height or height<240 or height>900 or height~=math.floor(height) then
        return nil,"Window size: width 340-1200, height 240-900, whole numbers only."
    end
    if values.mode~="auto" and values.mode~="manual" then return nil,"Choose automatic or manual rotation." end
    if values.skin~="auto" and values.skin~="yes" and values.skin~="no" then return nil,"Choose a Skinning detection mode." end
    local partner=trim(values.partner)
    local partnerKey
    if values.mode=="manual" then
        if partner=="" or #partner>100 or partner:find("[|%c]") then
            return nil,"Manual mode needs a partner name (up to 100 characters, no pipes)."
        end
        partnerKey=nameKey(partner)
        if not partnerKey or partnerKey==ownKey then return nil,"Choose a manual partner other than yourself." end
    end
    return {source=source,tsmSource=expression,width=width,height=height,
        mode=values.mode,skin=values.skin,partner=partner,partnerKey=partnerKey,
        corpseSound=not not values.corpseSound,corpseAlerts=not not values.corpseAlerts,
        corpseGlow=not not values.corpseGlow,hideCorpseCombat=not not values.hideCorpseCombat,
        minimapShown=not not values.minimapShown,paused=not not values.paused,
        resetPosition=not not values.resetPosition}
end
function SkinningOptions.New(config)
    local frame=CreateFrame("Frame","SkinningRotationOptionsFrame",UIParent,"BackdropTemplate")
    frame:SetSize(520,470); frame:SetPoint("CENTER"); frame:SetClampedToScreen(true)
    frame:SetFrameStrata("DIALOG"); frame:SetMovable(true); frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart",function(f) f:StartMoving() end)
    frame:SetScript("OnDragStop",function(f) f:StopMovingOrSizing() end)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    frame:SetBackdropColor(.045,.065,.09,.98); frame:SetBackdropBorderColor(.26,.32,.40,1)
    if UIParent.GetWidth and UIParent.GetHeight then
        local width,height=UIParent:GetWidth(),UIParent:GetHeight()
        if width>0 and height>0 then frame:SetScale(math.min(1,width/540,height/490)) end
    end
    if type(UISpecialFrames)=="table" then UISpecialFrames[#UISpecialFrames+1]="SkinningRotationOptionsFrame" end
    local function text(parent,label,x,y,width,template)
        local f=parent:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall")
        f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y); f:SetWidth(width); f:SetJustifyH("LEFT")
        f:SetWordWrap(true); f:SetText(label); return f
    end
    text(frame,"SKINNING ROTATION - OPTIONS",16,-14,460,"GameFontNormal")
    text(frame,"Settings are saved per character. Changes apply when you click Save.",16,-34,484)
    local close=CreateFrame("Button",nil,frame,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT"); close:SetScript("OnClick",function() frame:Hide() end)
    local pages,tabs,controls={},{},{}
    frame.controls=controls
    local function selectPage(name)
        for key,page in pairs(pages) do page:SetShown(key==name); tabs[key]:SetEnabled(key~=name) end
    end
    for i,name in ipairs({"General","Pricing","Rotation","Window"}) do
        local page=CreateFrame("Frame",nil,frame)
        page:SetPoint("TOPLEFT",frame,"TOPLEFT",16,-99); page:SetSize(484,286)
        pages[name]=page
        local tab=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
        tab:SetSize(116,25); tab:SetPoint("TOPLEFT",frame,"TOPLEFT",16+(i-1)*122,-62)
        tab:SetText(name); tab:SetScript("OnClick",function() selectPage(name) end); tabs[name]=tab
    end
    local function check(page,key,label,y)
        local b=CreateFrame("CheckButton",nil,pages[page],"UICheckButtonTemplate")
        b:SetSize(26,26); b:SetPoint("TOPLEFT",pages[page],"TOPLEFT",0,y)
        text(b,label,32,-6,420,"GameFontHighlight")
        controls[key]=b; return b
    end
    check("General","corpseSound","Play a sound for a ready corpse on my turn",0)
    check("General","corpseAlerts","Show corpse reminders",-34)
    check("General","corpseGlow","Show skin icons on visible nameplates",-68)
    check("General","hideCorpseCombat","Hide corpse reminders and icons in combat",-102)
    check("General","minimapShown","Show minimap button",-136)
    check("General","paused","Pause my rotation participation",-170)
    text(pages.General,"Pausing participation does not delete personal history. Sound requires corpse reminders and a confirmed ready corpse.",0,-218,480)
    local function edit(page,key,label,y,width,x)
        x=x or 0
        text(pages[page],label,x,y,width,"GameFontNormal")
        local e=CreateFrame("EditBox",nil,pages[page],"InputBoxTemplate")
        e:SetSize(width,26); e:SetPoint("TOPLEFT",pages[page],"TOPLEFT",x+5,y-23)
        e:SetAutoFocus(false)
        e:SetScript("OnEscapePressed",function() frame:Hide() end)
        e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        controls[key]=e; return e
    end
    local function choice(page,key,label,y,choices)
        text(pages[page],label,0,y,480,"GameFontNormal")
        local b=CreateFrame("Button",nil,pages[page],"UIPanelButtonTemplate")
        b:SetSize(330,27); b:SetPoint("TOPLEFT",pages[page],"TOPLEFT",0,y-23)
        function b:SetValue(value)
            self.value=value
            for _,item in ipairs(choices) do if item[1]==value then self:SetText(item[2]); return end end
        end
        b:SetScript("OnClick",function(self)
            for i,item in ipairs(choices) do
                if item[1]==self.value then self:SetValue(choices[i%#choices+1][1]); return end
            end
        end)
        controls[key]=b; return b
    end
    choice("Pricing","source","Pricing addon (click to change)",0,{{"tsm","TradeSkillMaster"},{"auctionator","Auctionator"}})
    local expression=edit("Pricing","tsmSource","TSM price expression",-78,460)
    -- Accept an invalid draft so validation can explain it instead of truncating it.
    expression:SetMaxLetters(256)
    text(pages.Pricing,"Default: dbmarket. Maximum 64 characters. Prices require installed addon data for your realm; missing prices stay unpriced.",0,-144,480)
    text(pages.Pricing,"Changing the source revalues collected materials. These are reference prices, not wallet gold or realized profit.",0,-208,480)
    choice("Rotation","mode","Rotation mode (click to change)",0,{{"auto","Automatic group rotation"},{"manual","Manual two-player rotation"}})
    edit("Rotation","partner","Manual partner (full character name)",-70,460):SetMaxLetters(256)
    choice("Rotation","skin","My Skinning profession (click to change)",-145,
        {{"auto","Detect automatically (recommended)"},{"yes","Override: I have Skinning"},{"no","Override: I do not have Skinning"}})
    text(pages.Rotation,"Observed skinners without the addon are shown separately. Only reporting addon users enter automatic rotation. Active AV/PvP chat lockdown blocks sync.",0,-219,480)
    edit("Window","width","Main window width (340-1200)",0,226,0):SetMaxLetters(16)
    edit("Window","height","Main window height (240-900)",0,226,250):SetMaxLetters(16)
    check("Window","resetPosition","Reset main window position when saving",-70)
    local defaults=CreateFrame("Button",nil,pages.Window,"UIPanelButtonTemplate")
    defaults:SetSize(220,26); defaults:SetPoint("TOPLEFT",pages.Window,"TOPLEFT",0,-116)
    defaults:SetText("Use default size and position")
    defaults:SetScript("OnClick",function()
        controls.width:SetText("460"); controls.height:SetText("340"); controls.resetPosition:SetChecked(true)
    end)
    controls.defaults=defaults
    text(pages.Window,"You can also resize the main window by dragging its bottom-right corner. Resetting the window keeps counters, history and other settings.",0,-165,480)
    local function action(label,x,callback)
        local b=CreateFrame("Button",nil,pages.General,"UIPanelButtonTemplate")
        b:SetSize(150,25); b:SetPoint("TOPLEFT",pages.General,"TOPLEFT",x,-258); b:SetText(label)
        b:SetScript("OnClick",callback); return b
    end
    controls.sync=action("Refresh group",0,config.sync)
    controls.diagnostics=action("Print diagnostics",158,config.diagnostics)
    local errorText=text(frame,"",16,-394,484)
    errorText:SetTextColor(1,.4,.35); errorText:SetHeight(32)
    local function bottom(label,x,width)
        local b=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
        b:SetSize(width,26); b:SetPoint("BOTTOMLEFT",frame,"BOTTOMLEFT",x,13); b:SetText(label); return b
    end
    local save=bottom("Save",316,90)
    local cancel=bottom("Cancel",414,90)
    cancel:SetScript("OnClick",function() frame:Hide() end)
    controls.save,controls.cancel,controls.close,controls.tabs=save,cancel,close,tabs
    local bools={"corpseSound","corpseAlerts","corpseGlow","hideCorpseCombat","minimapShown","paused","resetPosition"}
    local function values()
        local result={}
        for _,key in ipairs(bools) do result[key]=controls[key]:GetChecked() end
        for _,key in ipairs({"tsmSource","partner","width","height"}) do result[key]=controls[key]:GetText() end
        for _,key in ipairs({"source","mode","skin"}) do result[key]=controls[key].value end
        return result
    end
    save:SetScript("OnClick",function()
        local ok,reason=config.save(values())
        if not ok then errorText:SetText(reason or "Could not save settings."); return end
        frame:Hide()
    end)
    local self={frame=frame,controls=controls}
    function self:Show()
        local current=config.read()
        for _,key in ipairs(bools) do controls[key]:SetChecked(not not current[key]) end
        for _,key in ipairs({"tsmSource","partner","width","height"}) do controls[key]:SetText(tostring(current[key] or "")); controls[key]:ClearFocus() end
        for _,key in ipairs({"source","mode","skin"}) do controls[key]:SetValue(current[key]) end
        errorText:SetText(""); selectPage("General"); frame:Show()
    end
    frame:Hide()
    return self
end

