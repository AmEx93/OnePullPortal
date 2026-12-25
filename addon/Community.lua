local _, P = ...
local realm="forever-eu-pvp"
local function now() return time() end
local categories={unpaid="Nicht bezahlt",trade="Handelsproblem",abuse="Belästigung",other="Sonstiges"}
P.community={entries={},updated=0}
function P.LoadCommunity()
 local s=P.communitySnapshot
 local result={entries={},updated=0}
 if type(s)=="table" and s.schema==1 and s.realm==realm and type(s.updated)=="number"
  and s.updated>0 and s.updated<=now()+300 and type(s.entries)=="table" then
  result.updated=s.updated
  for i,e in ipairs(s.entries) do
   if i>5000 then break end
   if type(e)=="table" and type(e.name)=="string" and categories[e.category] and type(e.expires)=="number" and e.expires>now() then
    local key,name=P.PlayerKey(e.name)
    if key then result.entries[key]={name=name,reason=categories[e.category],expires=e.expires} end
   end
  end
 end
 P.community=result
end
-- The companion cannot be queried live from the game sandbox.
-- The local status is a snapshot, not an online-presence guarantee.
function P.ClientStatusText()
 local s=P.clientStatus
 if type(s)~="table" or s.schema~=1 or type(s.checked)~="number" or s.checked<=0 or s.checked>now()+300 then
  return "Sync: kein Status","unknown"
 end
 local age=math.max(0,now()-s.checked)
 local stamp=date("%H:%M:%S",s.checked)
 if age>30 then return "Sync: Stand "..stamp,"stale" end
 if s.state=="connected" then return "Sync: OK vor "..age.."s","ok" end
 if s.state=="closed" then return "Sync: beendet (Stand)","offline" end
 if s.state=="offline" then return "Sync: offline (Stand)","offline" end
 return "Sync: kein Status","unknown"
end
function P.CommunityFresh()
 return P.community.updated>0 and now()-P.community.updated<=7*86400
end
function P.CommunityEntry(key)
 if not P.CommunityFresh() then return nil end
 local e=P.community.entries[key]
 if e and e.expires>now() then return e end
end
function P.CommunityBlocked(key)
 return P.db.settings.communityBlock and P.CommunityEntry(key)~=nil
end
function P.CommunityCount()
 local n=0
 if P.CommunityFresh() then for key in pairs(P.community.entries) do if P.CommunityEntry(key) then n=n+1 end end end
 return n
end
-- Explicitly limited local export. No player/account identity, chat history,
-- payment information or reasons from the personal blacklist are exported.
-- Character names in candidates remain local unless the companion user
-- explicitly presses Send Report for a selected character and category.
function P.SyncExport()
 if not P.db then return end
 local old=OnePullPortalSyncDB
 local id=type(old)=="table" and old.id or nil
 if type(id)~="string" or not id:match("^[%w_%-]+$") or #id<12 or #id>96 then
  id=tostring(now()).."-"..string.format("%06d",math.random(0,999999)).."-"..string.format("%06d",math.random(0,999999)).."-"..string.format("%06d",math.random(0,999999))
 end
 local t=P.db.totals; local candidates={}
 for _,e in pairs(P.db.blacklist) do
  if type(e)=="table" and type(e.name)=="string" and #e.name<=160 then candidates[#candidates+1]=e.name end
 end
 table.sort(candidates)
 while #candidates>1000 do table.remove(candidates) end
 local daily,destinations={},{}
 if P.CommunityMetrics then daily,destinations=P.CommunityMetrics() end
 OnePullPortalSyncDB={schema=1,daily=daily,destinations=destinations,id=id,portals=t.portals or 0,water=t.water or 0,food=t.food or 0,candidates=candidates,updated=now()}
end
