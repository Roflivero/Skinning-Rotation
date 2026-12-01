-- Local per-character evening ledger. No remote totals are inferred.
SkinningHistory = {}
local function readable(v)
    if type(issecretvalue)=="function" then local ok,s=pcall(issecretvalue,v); if not ok or s then return false end end
    return true
end
function SkinningHistory.New(owner)
    owner.history=owner.history or {runs={},nextID=0}
    local h=owner.history
    local self={db=h}
    if h.current then
        local id=h.current.id; h.current=nil
        for _,r in ipairs(h.runs) do if r.id==id then h.current=r; break end end
    end
    function self:NewEvening()
        h.nextID=h.nextID+1
        h.evening={id=h.nextID,name="Evening",skins=0,items={},observed={}}
        h.current=nil; h.location=nil
    end
    if not h.evening then self:NewEvening() end
    function self:Location()
        if type(GetInstanceInfo)~="function" then return end
        local ok,name,kind,_,_,_,_,_,id=pcall(GetInstanceInfo)
        if not ok or not readable(name) or not readable(kind) or not readable(id) then return end
        if kind~="party" and kind~="raid" then h.location=nil; h.current=nil; return end
        if type(name)~="string" or type(id)~="number" then return end
        local key=tostring(id)..":"..kind
        if h.location==key and h.current then return end
        h.location=key; h.nextID=h.nextID+1
        local r={id=h.nextID,evening=h.evening.id,name=name,started=GetServerTime(),skins=0,items={},observed={}}
        h.runs[#h.runs+1]=r; h.current=r
        -- Bounded saved history; current evening total is independent of retention.
        if #h.runs>200 then table.remove(h.runs,1) end
    end
    function self:Skin()
        h.evening.skins=h.evening.skins+1
        if h.current then h.current.skins=h.current.skins+1 end
    end
    function self:Loot(link,q)
        for _,r in ipairs({h.evening,h.current}) do r.items[link]=(r.items[link] or 0)+q end
    end
    function self:Observe(key,cast)
        self.seen=self.seen or {}
        local now=GetTime()
        for token,seen in pairs(self.seen) do if now-seen>60 then self.seen[token]=nil end end
        local token=key..":"..cast
        if self.seen[token] then return false end
        self.seen[token]=now
        for _,r in ipairs({h.evening,h.current}) do r.observed[key]=(r.observed[key] or 0)+1 end
        return true
    end
    function self:Value(r,valuation)
        local total,missing=0,0
        for link,q in pairs(r.items) do local p=valuation:Price(link); if p then total=total+p*q else missing=missing+q end end
        return total,missing
    end
    return self
end
