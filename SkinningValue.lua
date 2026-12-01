-- Skinning loot attribution and reference-price valuation. No gameplay actions.
SkinningValue = {}
SkinningValue.SPELLS = { [8613]=true, [8617]=true, [8618]=true, [10768]=true }
local function secret(v)
    if type(issecretvalue)~="function" then return false end
    local ok,result=pcall(issecretvalue,v)
    return not ok or result==true
end
local function integer(v,maximum)
    return not secret(v) and type(v)=="number" and v>=0 and v<=maximum and v==math.floor(v)
end
local function text(v)
    return not secret(v) and type(v)=="string" and #v<=2048
end
local function attempt(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok and not secret(value) then return value end
end
-- Match the client's localized self-loot formats, including positional placeholders.
local function escape(v)
    return (v:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1"))
end
local function selfQuantity(message,format,link)
    if not text(format) then return nil end
    local pattern=format:gsub("%%(%d+)%$([sd])",function(_,kind)
        return kind=="s" and "\001LINK\001" or "\001COUNT\001"
    end)
    pattern=pattern:gsub("%%s","\001LINK\001"):gsub("%%d","\001COUNT\001")
    local multiple=pattern:find("\001COUNT\001",1,true)~=nil
    pattern=escape(pattern):gsub("\001LINK\001",function() return escape(link) end):gsub("\001COUNT\001","(%%d+)")
    local matched=message:match("^"..pattern.."$")
    if matched then return multiple and tonumber(matched) or 1 end
end
function SkinningValue.New(owner)
    if type(owner.valuation)~="table" or owner.valuation.schema~=1 then
        owner.valuation={schema=1,items={},source="tsm",tsmSource="dbmarket"}
    end
    local v=owner.valuation
    if type(v.items)~="table" then v.items={} end
    if v.source~="auctionator" then v.source="tsm" end
    if type(v.tsmSource)~="string" or #v.tsmSource==0 or #v.tsmSource>64 or v.tsmSource:find("[|%c]") then v.tsmSource="dbmarket" end
    local self={db=v,total=0,missing=0,context=nil,lastCast=nil}
    function self:Reset()
        self.db.items={}; self.total=0; self.missing=0; self.context=nil
    end
    function self:Price(link)
        local price
        if self.db.source=="auctionator" then
            local api=Auctionator and Auctionator.API and Auctionator.API.v1
            price=api and attempt(api.GetAuctionPriceByItemLink,"SkinningRotation",link)
        else
            local item=TSM_API and attempt(TSM_API.ToItemString,link)
            if type(item)=="string" then price=attempt(TSM_API.GetCustomPriceValue,self.db.tsmSource,item) end
        end
        if integer(price,1e12) and price>0 then return price end
    end
    function self:Revalue()
        local total,missing=0,0
        for link,quantity in pairs(self.db.items) do
            if text(link) and integer(quantity,1e9) then
                local price=self:Price(link)
                if price and total+price*quantity<1e15 then total=total+price*quantity else missing=missing+quantity end
            end
        end
        local changed=total~=self.total or missing~=self.missing
        self.total,self.missing=total,missing
        return changed
    end
    function self:SourceLabel()
        return self.db.source=="tsm" and ("TSM:"..self.db.tsmSource) or "Auctionator"
    end
    function self:SetSource(source)
        if source~="tsm" and source~="auctionator" then return false end
        self.db.source=source; self:Revalue(); return true
    end
    function self:Commit()
        local ctx=self.context
        if not ctx or not ctx.success then return false end
        local changed=false
        for link,quantity in pairs(ctx.received) do
            if quantity>0 then
                self.db.items[link]=(self.db.items[link] or 0)+quantity
                if self.onLoot then self.onLoot(link,quantity) end
                ctx.received[link]=0; changed=true
            end
        end
        if changed then self:Revalue() end
        return changed
    end
    function self:Event(event,grouped,...)
        if not grouped then self.context=nil; return false end
        if event=="UNIT_SPELLCAST_SENT" then
            local unit,_,guid,id=...
            return self:Event("UNIT_SPELLCAST_START",grouped,unit,guid,id)
        end
        local now=GetTime()
        if self.context and now>self.context.expires then self.context=nil end
        if event=="UNIT_SPELLCAST_START" or event=="UNIT_SPELLCAST_SUCCEEDED" or event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" then
            local unit,guid,id=...
            if secret(unit) or unit~="player" or secret(id) then return false end
            if event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" then self.context=nil; return false end
            if not SkinningValue.SPELLS[id] then if event=="UNIT_SPELLCAST_START" then self.context=nil end; return false end
            if event=="UNIT_SPELLCAST_START" then
                self.context={expires=now+15,slots={},received={},success=false,opened=false}
                return false
            end
            if not secret(guid) and guid and self.lastCast==guid then return false end
            if not secret(guid) then self.lastCast=guid end
            self.context=self.context or {slots={},received={},opened=false}
            self.note="successful Skinning; waiting for confirmed self-loot"; self.context.success=true; self.context.expires=now+(self.context.opened and 120 or 3)
            return self:Commit()
        end
        local ctx=self.context
        if not ctx then return false end
        if event=="LOOT_READY" or event=="LOOT_OPENED" then
            if ctx.closed then self.context=nil; return false end
            if ctx.opened then return false end
            local count=attempt(GetNumLootItems)
            if not integer(count,100) then return false end
            if count==0 then self.note="Skinning loot window empty or already autolooted"; return false end
            ctx.opened=true; self.note="skinning loot window: "..count.." slots"
            for slot=1,count do
                local link=attempt(GetLootSlotLink,slot)
                local ok,_,_,quantity=pcall(GetLootSlotInfo,slot)
                if ok and text(link) and link:find("|Hitem:",1,true) and integer(quantity,100000) and quantity>0 then
                    ctx.slots[link]=(ctx.slots[link] or 0)+quantity
                end
            end
            ctx.expires=now+120
        elseif event=="LOOT_CLOSED" then
            ctx.closed=true; ctx.expires=now+1
        elseif event=="CHAT_MSG_LOOT" then
            local message=...
            if not text(message) then return false end
            local link
            for candidate,available in pairs(ctx.slots) do
                if available>0 and message:find(candidate,1,true) then link=candidate; break end
            end
            if not link then return false end
            for _,format in ipairs({LOOT_ITEM_SELF or false,LOOT_ITEM_SELF_MULTIPLE or false,LOOT_ITEM_PUSHED_SELF or false,LOOT_ITEM_PUSHED_SELF_MULTIPLE or false}) do
                local q=selfQuantity(message,format,link)
                if integer(q,100000) and q>0 and q<=ctx.slots[link] then
                    ctx.slots[link]=ctx.slots[link]-q
                    ctx.received[link]=(ctx.received[link] or 0)+q; self.note="confirmed Skinning loot: "..q.." units"
                    return self:Commit()
                end
            end
        end
        return false
    end
    self:Revalue()
    return self
end

