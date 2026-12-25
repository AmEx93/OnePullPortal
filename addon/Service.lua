local _, P = ...
local function clock() return GetTime() end
local function now() return time() end
local function blocked(v) return issecretvalue and issecretvalue(v) end
local function clean(n)
 if blocked(n) or type(n)~="string" then return nil end
 n=n:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("%s*%-+%s*$",""):gsub("^%s+",""):gsub("%s+$",""):gsub("%s+"," ")
 if n=="" or n==UNKNOWNOBJECT or n:find("|",1,true) then return nil end
 return n
end
P.inviteCooldown={}; P.otherGroupUntil={}; P.cancelledInvites={}; P.whisperCooldown={}; P.context={}; P.departures={}; P.served={}; P.lastAdvert=-100000
-- Forever has first/surname, NOT first/realm. The space in the full name is important.
function P.PlayerKey(name)
 local n=clean(name); if not n then return nil end
 local key=P.Normalize(n):match("^%s*(.-)%s*$")
 if key=="" then return nil end
 return key,n
end
function P.UnitFull(unit)
 if GetUnitName then local name=clean(GetUnitName(unit,true)); if name then return name end end
 local first,last=UnitFullName(unit)
 first=clean(first); last=clean(last)
 if not first then return nil end
 if last and not first:find(" ",1,true) then return first.." "..last end
 return first
end
function P.Migrate()
 local d=P.db
 if d.identityVersion==2 then return end
 local function migrateMap(old,customers)
  local result={}
  for k,v in pairs(old) do
   local key,name=P.PlayerKey(v.name or k)
   if key then
    v.name=name
    if not result[key] then result[key]=v elseif customers then
     local a=result[key]
     for _,field in ipairs({"paid","portals","water","food","trades","orders"}) do a[field]=(a[field] or 0)+(v[field] or 0) end
     a.last=math.max(a.last or 0,v.last or 0)
    elseif (v.time or 0)>(result[key].time or 0) then result[key]=v end
   end
  end
  return result
 end
 d.customers=migrateMap(d.customers,true); d.blacklist=migrateMap(d.blacklist,false)
 for _,h in ipairs(d.history) do local key,name=P.PlayerKey(h.name or h.key); if key then h.key=key; h.name=name end end
 d.schema=2; d.identityVersion=2
end
function P.UnitFor(q)
 if not q then return nil end
 for i=1,GetNumSubgroupMembers() do
  local u="party"..i
  if P.PlayerKey(P.UnitFull(u))==q.key then return u end
 end
end
function P.InParty(q) return P.UnitFor(q)~=nil end
function P.LocationName() return (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or "?" end
function P.LocalCity()
 local name=P.Normalize(P.LocationName())
 for _,c in ipairs(P.cities) do if P.Has(name,P.db.settings.aliases[c.id]) then return c.id end end
end
local function inRange(unit,index)
 if not unit or not CheckInteractDistance or InCombatLockdown() then return nil end
 local ok,v=pcall(CheckInteractDistance,unit,index)
 if not ok or blocked(v) then return nil end
 return v==true or v==1
end
function P.Location(q)
 local unit=P.UnitFor(q)
 if not unit then
  for _,u in ipairs({"target","mouseover"}) do
   if P.PlayerKey(P.UnitFull(u))==q.key then unit=u; break end
  end
 end
 if unit then
  local close=inRange(unit,2); if close then return "trade",unit end
  local near=inRange(unit,4); if near then return "near",unit end
  if close==false and near==false then return "far",unit end
  return "unknown",unit
 end
 local city=P.LocalCity()
 if q.pickup and city and q.pickup~=city then return "far" end
 if q.localEvidence or (city and q.pickup==city) then return "local" end
 return "unknown"
end
P.locationLabels={trade="Handelsreichweite",near="In der Nähe",["local"]="Gleiche Zone",far="Zu weit",unknown="Standort unbekannt"}
function P.Ready(q) return q and q.paid>=P.Price(q) and q.deliveredWater>=q.water and q.deliveredFood>=q.food end
-- Invitations and service are a shared queue. Destination grouping only
-- happens at cast time, not when choosing whom to invite.
function P.Batch() return P.queue end
function P.BatchContains(q) return q and P.Find(q.key)==q end
function P.Pending(q)
 return q and q.invited and not P.InParty(q) and clock()-(q.invitedAt or 0)<65
end
function P.InviteCounts()
 local pending=0
 for _,q in ipairs(P.queue) do if P.Pending(q) then pending=pending+1 end end
 for _,q in pairs(P.cancelledInvites) do if P.Pending(q) then pending=pending+1 end end
 return GetNumSubgroupMembers(),pending
end
function P.Current()
 if P.practice then return P.practiceOrder end
 if P.trade and not P.trade.closed then return P.trade.q end
 for _,q in ipairs(P.queue) do if P.InParty(q) and not P.Ready(q) and P.Location(q)=="trade" then return q end end
 for _,q in ipairs(P.queue) do if P.InParty(q) and not P.Ready(q) and P.Location(q)=="unknown" then return q end end
 for _,q in ipairs(P.queue) do if P.InParty(q) and not P.Ready(q) then return q end end
 for _,q in ipairs(P.queue) do if P.InParty(q) and P.Ready(q) then return q end end
 for _,q in ipairs(P.queue) do if P.Pending(q) then return q end end
 for _,q in ipairs(P.queue) do if not q.inviteFailed then return q end end
 return P.queue[1]
end
function P.PaymentState(q)
 local price=P.Price(q); local paid=math.max(0,q.paid or 0)
 if (q.quoteMode or P.db.settings.priceMode)=="tip" then return paid>0 and "Trinkgeld" or "Freiwillig",paid>0 end
 if price<=0 then return paid>0 and "Trinkgeld" or "Kostenlos",paid>0 end
 if paid>=price then return "Bezahlt",true end
 return "Offen: "..P.Money(price-paid),false
end
function P.DisplayQueue()
 if P.practice then return {P.practiceOrder} end
 local list={}
 for i,q in ipairs(P.queue) do
  local rank=3
  if P.trade and not P.trade.closed and P.trade.q==q then rank=0
  elseif (q.paid or 0)>0 then rank=q.paid>=P.Price(q) and 1 or 2
  elseif q.inviteFailed then rank=4 end
  list[#list+1]={q=q,index=i,rank=rank}
 end
 if P.db.settings.sortPaid then table.sort(list,function(a,b)if a.rank~=b.rank then return a.rank<b.rank end return a.index<b.index end) end
 local out={}; for _,item in ipairs(list) do out[#out+1]=item.q end
 return out
end
function P.CustomerInfo(q)
 local customer=q and P.db.customers[q.key]
 local orders=customer and (tonumber(customer.orders) or 0) or 0
 return customer,orders>=2 and "Stammkunde" or orders>=1 and "Wiederkehrend" or nil
end
function P.CustomerRating(key)
 local value=P.db.ratings and P.db.ratings[key] or nil
 return value=="preferred" and "Bevorzugt" or value=="caution" and "Vorsicht" or "Neutral",value
end
function P.CycleRating(key)
 if not key then return end
 P.db.ratings=P.db.ratings or {}
 local _,old=P.CustomerRating(key)
 if old=="preferred" then P.db.ratings[key]="caution" elseif old=="caution" then P.db.ratings[key]=nil else P.db.ratings[key]="preferred" end
 return P.CustomerRating(key)
end
function P.InviteStatus(q)
 if not q then return "—","muted" end
 if P.practice then return q.status,"purple" end
 if P.HasObservedPortal and P.HasObservedPortal(q) then return "Portal gewirkt · bestätigen","purple" end
 if P.InParty(q) then return "In Gruppe","green" end
 if q.inviteFailed then return q.status or "Einladung fehlgeschlagen","red" end
 if P.Pending(q) then return "Eingeladen · "..math.max(0,math.ceil(65-(clock()-q.invitedAt))).."s","amber" end
 if q.joined then return "Gruppe verlassen","red" end
 local range=P.Location(q)
 if range=="far" then return "Zu weit entfernt","red" end
 if range=="unknown" and not P.db.settings.allowUnknownPickup then return "Standort unbekannt","amber" end
 local joined,pending=P.InviteCounts()
 if joined+pending>=math.max(1,math.min(4,P.db.settings.batchMax or 4)) then return "Wartet · Plätze belegt","amber" end
 if P.portalUntil and clock()<P.portalUntil then return "Wartet · Portal offen","amber" end
 return q.status or "Wartet","muted"
end
function P.CanWhisper(q)
 local w=P.whisperCooldown[q.key]
 return not w or clock()-w.start>=1800 or w.count<4
end
function P.WhisperSent(q)
 local w=P.whisperCooldown[q.key]
 if not w or clock()-w.start>=1800 then w={start=clock(),count=0}; P.whisperCooldown[q.key]=w end
 w.count=w.count+1
end
local function spacing()
 return math.max(.5,math.min(5,P.db.settings.inviteSpacing or .6))
end
function P.CanInvite(q,manual)
 if not P.CanWork() or P.practice or not q or not P.BatchContains(q) or P.InParty(q) or P.db.blacklist[q.key] or (P.CommunityBlocked and P.CommunityBlocked(q.key)) then return false end
 if IsInRaid() or (IsInGroup() and not UnitIsGroupLeader("player")) then return false end
 if P.portalUntil and clock()<P.portalUntil then return false end
 if P.Pending(q) or (not manual and (q.joined or q.invited or q.inviteFailed)) then return false end
 if P.otherGroupUntil[q.key] and clock()<P.otherGroupUntil[q.key] then return false end
 if clock()-P.lastInvite<spacing() then return false end
 local last=P.inviteCooldown[q.key]
 if last and clock()-last<300 then return false end
 if now()-q.created>P.db.settings.expireSeconds and not (manual and P.HasSettlement(q)) then return false end
 local range=P.Location(q)
 if range=="far" or (range=="unknown" and not manual and not P.db.settings.allowUnknownPickup) then return false end
 -- Only our own customers may be in the party. Outstanding invitations count
 -- against the actual four guest seats, but they no longer block other seats.
 for i=1,GetNumSubgroupMembers() do
  local key=P.PlayerKey(P.UnitFull("party"..i))
  if not key or not (P.Find(key) or P.departures[key] or P.served[key]) then return false end
 end
 local joined,pending=P.InviteCounts()
 local limit=math.max(1,math.min(4,math.floor(P.db.settings.batchMax or 4)))
 return joined+pending<limit
end
-- Prefer matching existing/pending destinations, but never leave a free
-- eligible seat idle. Long-waiting orders override preferences.
function P.NextInvite(manual)
 local candidates={}
 for _,q in ipairs(P.queue) do if P.CanInvite(q,manual) then candidates[#candidates+1]=q end end
 if #candidates==0 then return nil end
 local s=P.db.settings
 if not s.smartGroups and not s.preferRegular then return candidates[1] end
 local anchors,waiting={},{}
 for _,q in ipairs(P.queue) do
  if q.city and (P.InParty(q) or P.Pending(q)) then anchors[q.city]=(anchors[q.city] or 0)+1 end
 end
 for _,q in ipairs(candidates) do if q.city then waiting[q.city]=(waiting[q.city] or 0)+1 end end
 local best,bestRank
 for i,q in ipairs(candidates) do
  local age=math.max(0,now()-q.created)
  local _,rating=P.CustomerRating(q.key); local customer=P.db.customers[q.key]
  local preferred=s.preferRegular and (rating=="preferred" and 2 or (rating~="caution" and customer and (customer.orders or 0)>=2 and 1 or 0)) or 0
  local rank={
   P.HasSettlement(q) and 1 or 0,
   age>=math.min(45,s.expireSeconds/2) and 1 or 0,
   s.smartGroups and q.city and (anchors[q.city] or 0) or 0,
   s.smartGroups and q.city and (waiting[q.city] or 0) or 0,
   preferred,age,-i
  }
  -- Among aged requests, oldest first; route priority must not starve them.
  if rank[2]==1 then rank[3]=0; rank[4]=0; rank[5]=0 end
  local better=not bestRank
  if bestRank then for j,v in ipairs(rank) do if v~=bestRank[j] then better=v>bestRank[j]; break end end end
  if better then best=q; bestRank=rank end
 end
 return best
end
function P.ScheduleInvitePump()
 if not C_Timer or not C_Timer.After or P.inviteTimer then return end
 P.inviteTimer=true
 C_Timer.After(spacing()+.05,function()
  P.inviteTimer=false
  if P.db and P.active then P.Pump() end
 end)
end
function P.Invite(q,manual)
 if not P.CanInvite(q,manual) then return end
 local fn=(C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
 if not fn then q.status="API fehlt"; q.inviteFailed=true; q.failureAt=clock(); return P.Refresh() end
 P.lastInvite=clock(); P.lastInviteKey=q.key; P.inviteCooldown[q.key]=clock()
 q.invited=true; q.joined=false; q.invitedByUs=true; q.invitedAt=clock(); q.status="Einladung angefragt"; q.inviteFailed=false
 local ok,err=pcall(fn,q.name)
 if not ok then
  P.db.settings.autoInvite=false; q.invited=false; q.status="API blockiert"; q.inviteFailed=true; q.failureAt=clock()
  P.Log("Invite: "..tostring(err)); return P.Refresh()
 end
 P.Log("InviteUnit: "..q.name)
 if P.db.settings.whisperOnInvite and q.invited and not q.inviteFailed then P.Message(q,"invite") end
 P.ScheduleInvitePump()
 P.Refresh()
end
function P.InviteError(msg)
 if blocked(msg) or type(msg)~="string" then return end
 local lower=P.Normalize(msg)
 local reason
 if P.Has(lower,"abgelehnt,lehnt,declined,declines,hat die einladung abgelehnt") then reason="Abgelehnt"
 elseif P.Has(lower,"already in a group,already in group,already in a party,bereits in einer gruppe,bereits in gruppe") then reason="Bereits in Gruppe"
 elseif P.Has(lower,"nicht auffindbar,nicht gefunden,nicht online,kein spieler,not found,not online,no player") then reason="Nicht auffindbar"
 elseif P.Has(lower,"ignores you,ignoring you,ignoriert euch,ignoriert dich") then reason="Ignoriert dich"
 else return end
 local changed=false
 -- For an "already in another group" failure, identify exactly one pending
 -- invitation before dropping it. A generic message is only attributable
 -- when a single, very recent invitation is outstanding.
 local groupTarget
 if reason=="Bereits in Gruppe" then
  local named,pending={},{}
  for _,q in ipairs(P.queue) do
   if P.Pending(q) then pending[#pending+1]=q; if lower:find(P.Normalize(q.name),1,true) then named[#named+1]=q end end
  end
  if #named==1 then groupTarget=named[1]
  elseif #named==0 and #pending==1 and select(2,P.InviteCounts())==1 and pending[1].key==P.lastInviteKey and clock()-P.lastInvite<=2 then
   local generic={[" spieler ist bereits in einer gruppe "]=true,[" der spieler ist bereits in einer gruppe "]=true,[" player is already in a group "]=true,[" player already in a group "]=true,[" that player is already in a group "]=true,[" already in a group "]=true,[" bereits in einer gruppe "]=true,[" player is already in a party "]=true}
   if generic[lower] and (not P.lastGenericGroupError or clock()-P.lastGenericGroupError>=2) then groupTarget=pending[1]; P.lastGenericGroupError=clock() end
  end
 end
 for i=#P.queue,1,-1 do
  local q=P.queue[i]
  if P.Pending(q) and ((reason=="Bereits in Gruppe" and q==groupTarget) or (reason~="Bereits in Gruppe" and lower:find(P.Normalize(q.name),1,true))) then
   q.invited=false; q.status=reason; q.inviteFailed=true; q.failureAt=clock(); q.inviteError=msg; P.Log(msg); changed=true
   if reason=="Bereits in Gruppe" and (q.paid or 0)==0 and (q.deliveredWater or 0)==0 and (q.deliveredFood or 0)==0 and not (P.trade and P.trade.q==q) then
    table.remove(P.queue,i)
    -- Not a blacklist entry. Suppress repeated requests briefly, then allow
    -- a fresh invitation without the normal five-minute invitation cooldown.
    P.otherGroupUntil[q.key]=clock()+60
    P.inviteCooldown[q.key]=clock()-240
    P.context[q.key]=nil
    P.Log("Andere Gruppe - Anfrage entfernt: "..q.name)
   end
  end
 end
 for key,q in pairs(P.cancelledInvites) do
  if lower:find(P.Normalize(q.name),1,true) then P.cancelledInvites[key]=nil; changed=true end
 end
 if changed then P.Pump() else P.Refresh() end
end
function P.MarkInviteBlocked()
 local q=P.Find(P.lastInviteKey)
 if q and P.Pending(q) and clock()-P.lastInvite<2 then
  q.invited=false; q.inviteFailed=true; q.failureAt=clock(); q.status="API blockiert"
 end
end
function P.Pump()
 if not P.CanWork() or P.practice then return P.Refresh() end
 for i=#P.queue,1,-1 do
  local q=P.queue[i]
  if P.InParty(q) then
   q.status="In Gruppe"; q.joined=true; q.inviteFailed=false
   if q.invited or q.invitedByUs then P.Message(q,"invite") end
   P.Message(q,"price")
  elseif q.invited and clock()-(q.invitedAt or 0)>=65 and not q.joined then
   q.invited=false; q.inviteFailed=true; q.failureAt=clock(); q.status="Keine Antwort"
  elseif not P.HasSettlement(q) and not P.OrderBusy(q) and now()-q.created>P.db.settings.expireSeconds and (not q.failureAt or clock()-q.failureAt>=30) and not P.Pending(q) then
   table.remove(P.queue,i); P.Log("Anfrage abgelaufen: "..q.name)
  elseif q.joined then q.status="Gruppe verlassen" end
 end
 for k,q in pairs(P.departures) do if not P.InParty(q) then P.departures[k]=nil end end
 for k,q in pairs(P.cancelledInvites) do if not P.Pending(q) then P.cancelledInvites[k]=nil end end
 for k,q in pairs(P.served) do if now()-q.completedAt>120 and not P.InParty(q) then P.served[k]=nil end end
 for k,c in pairs(P.context) do if now()-c.created>120 then P.context[k]=nil end end
 for k,untilTime in pairs(P.otherGroupUntil) do if clock()>=untilTime then P.otherGroupUntil[k]=nil end end
 for k,last in pairs(P.inviteCooldown) do if clock()-last>=300 then P.inviteCooldown[k]=nil end end
 for k,w in pairs(P.whisperCooldown) do if clock()-w.start>=1800 then P.whisperCooldown[k]=nil end end
 if P.db.settings.autoInvite then
  local nextOrder=P.NextInvite(false)
  if nextOrder then P.Invite(nextOrder,false) end
  -- New orders can arrive during the small spacing window. Recheck promptly.
  if clock()-P.lastInvite<spacing() then P.ScheduleInvitePump() end
 end
 P.Refresh()
end
local function bareCity(raw,settings)
 local normalized=P.Normalize(raw)
 for _,c in ipairs(P.cities) do
  for term in tostring(settings.aliases[c.id] or ""):gmatch("[^,;\n]+") do if normalized==P.Normalize(term) then return c.id end end
 end
end
function P.NewOrder(raw,name,whisper,localEvidence)
 if not P.active then return false,"Scanner pausiert" end
 if P.practice then return false,"Übungsmodus" end
 if not P.CanWork() then return false,"AFK oder Kampf" end
 if blocked(raw) or blocked(name) then return false,"Chatdaten eingeschränkt" end
 if type(raw)~="string" then return false,"Keine Nachricht" end
 local key,full=P.PlayerKey(name)
 if not key then return false,"Spielername fehlt" end
 if key==P.PlayerKey(P.UnitFull("player")) then return false,"Eigene Nachricht" end
 if P.db.blacklist[key] then return false,"Blacklist" end
 if P.CommunityBlocked and P.CommunityBlocked(key) then return false,"Community-Blacklist" end
 if P.cancelledInvites[key] and P.Pending(P.cancelledInvites[key]) then return false,"Einladung bereits verworfen" end
 local s=P.db.settings; local existing=P.Find(key)
 if whisper and P.IsCancellation(raw) then
  if existing and (P.HasSettlement(existing) or P.OrderBusy(existing)) then return false,"Storno prüfen – Handel / Zahlung vorhanden" end
  if existing then P.Message(existing,"cancel"); P.Remove(existing,false) end
  P.context[key]=nil; return false,"Storno"
 end
 -- Do not enqueue a new request from a player already in our group.
 -- An existing customer who has joined is still owed their service.
 if P.InParty({key=key}) then
  P.context[key]=nil
  return false,existing and "Kunde bereits in eigener Gruppe" or "Bereits in eigener Gruppe"
 end
 if not existing then
  for _,saved in ipairs(P.Recoverable()) do if saved.key==key and P.HasSettlement(saved) then return false,"Gespeicherter bezahlter Auftrag – erst wiederherstellen" end end
 end
 if not existing and P.otherGroupUntil[key] and clock()<P.otherGroupUntil[key] then return false,"Bereits in anderer Gruppe (60s Pause)" end
 local q,reason,lang,partial=P.Scan(raw,s,whisper)
 local context=P.context[key]
 if whisper and context and now()-context.created<=120 then
  local city=not q and reason=="Keine eindeutige Anfrage" and bareCity(raw,s) or nil
  if city and s.services.portal then
   q={city=city,water=s.services.water and context.water or 0,food=s.services.food and context.food or 0,lang=context.lang,pickup=context.pickup}
  elseif q and q.city then
   -- Keep supplies from the unresolved request unless the reply includes an
   -- explicit product quantity; never carry disabled services forward.
   if s.services.water and not q.mentionedWater then q.water=context.water or 0 end
   if s.services.food and not q.mentionedFood then q.food=context.food or 0 end
   q.pickup=q.pickup or context.pickup
  end
 end
 if not q then
  if whisper and (reason=="Zielstadt fehlt" or reason=="Mehrdeutige Zielstadt") and not existing and not context then
   local c={key=key,name=full,lang=lang or "en",created=now(),paid=0,water=partial and partial.water or 0,food=partial and partial.food or 0,pickup=partial and partial.pickup,sent={}}
   P.context[key]=c; P.Message(c,"askCity")
  end
  return false,reason or "Keine Anfrage"
 end
 P.chatStats.matched=P.chatStats.matched+1
 if q.city then
  local c=P.byCity[q.city]; local loc=P.LocalCity()
  if UnitFactionGroup("player")~=c.faction then return false,"Andere Fraktion" end
  if not P.Known(c.spell) then return false,"Portal nicht erlernt" end
  if loc==c.id then return false,"Ziel ist aktueller Standort" end
 end
 if existing then
  -- Refresh evidence and update corrections only before inviting/payment.
  if localEvidence then existing.localEvidence=true end
  if q.pickup then existing.pickup=q.pickup end
  if not existing.invited and not existing.joined and existing.paid==0 and existing.deliveredFood==0 and existing.deliveredWater==0 then
   local changed=existing.city~=q.city or existing.water~=q.water or existing.food~=q.food
   existing.city=q.city; existing.water=q.water; existing.food=q.food; existing.lang=q.lang; existing.raw=raw; if changed then P.Quote(existing) end
  end
  P.Pump(); return true,"Bestehender Kunde"
 end
 if #P.queue+#P.Recoverable()>=30 then P.Log("Warteschlange voll"); return false,"Warteschlange voll" end
 q.key=key; q.name=full; q.paid=0; q.deliveredWater=0; q.deliveredFood=0; q.sent={}; q.status="Wartet"; q.created=now(); q.raw=raw; q.localEvidence=localEvidence
 P.Quote(q); P.context[key]=nil
 table.insert(P.queue,q); P.chatStats.queued=P.chatStats.queued+1
 if s.sound and PlaySound and SOUNDKIT then pcall(PlaySound,SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856,"Master") end
 P.Log("Erkannt: "..full.." / "..P.OrderText(q))
 if P.Location(q)=="far" then P.Message(q,"tooFar") elseif P.Location(q)=="unknown" and not s.allowUnknownPickup then P.Message(q,"where") end
 if #P.queue>1 then P.Message(q,"wait") end
 P.Pump()
 return true,"Neuer Kunde"
end
function P.EditOrder(q,city,water,food,price)
 if not q or P.practice or P.Find(q.key)~=q or q.completed then return false,"Auftrag nicht mehr verfügbar." end
 if InCombatLockdown() or P.OrderBusy(q) then return false,"Erst Handel / Zauber abschließen." end
 if q.portalDone or (P.HasObservedPortal and P.HasObservedPortal(q)) then return false,"Portal bereits erfasst." end
 if city=="" then city=nil end
 local c=city and P.byCity[city]
 if city and (not c or c.faction~=UnitFactionGroup("player") or not P.Known(c.spell) or P.LocalCity()==city) then return false,"Dieses Portal ist hier nicht verfügbar." end
 local function valid(n,max) return type(n)=="number" and n>=0 and n<=max and n==math.floor(n) end
 if not valid(water,120) or not valid(food,120) or not valid(price,100000000) then return false,"Ungültige Menge / Preis." end
 if not city and water==0 and food==0 then return false,"Mindestens einen Dienst auswählen." end
 if water<q.deliveredWater or food<q.deliveredFood then return false,"Menge kleiner als bereits geliefert." end
 if P.HasSettlement(q) and price~=P.Price(q) then return false,"Preis nach Zahlung / Lieferung nicht mehr änderbar." end
 local previous=P.Price(q); q.city=city; q.water=water; q.food=food; q.quoteCopper=price; if price~=previous then q.quoteMode="minimum"; q.quoteOriginal=price; q.quoteDiscount=0 end
 q.status="Korrigiert"; P.Log("Auftrag korrigiert: "..q.name.." / "..P.OrderText(q)); P.Pump()
 return true
end
function P.HasObservedPortal(q)
 return q and q.city and (q.observedPortalCity==q.city or q.portalCastCounted==q.city)
end
function P.PortalBatch()
 if IsInRaid() then return nil,"Dienst nicht im Schlachtzug" end
 local waiting={}
 -- Mixed destinations are fine. Never knowingly expose a paid-service
 -- portal to an unpaid or unrelated group member.
 for i=1,GetNumSubgroupMembers() do
  local key=P.PlayerKey(P.UnitFull("party"..i)); local q=P.Find(key)
  if q then
   if P.HasObservedPortal(q) then return nil,"Gewirktes Portal zuerst bestätigen" end
   if not P.Ready(q) then return nil,"Offene Zahlung / Waren: "..q.name end
   if q.city then waiting[#waiting+1]=q end
  elseif not key or not P.served[key] then return nil,"Fremdes Gruppenmitglied – Gruppe prüfen" end
 end
 if #waiting==0 then return nil,"Kein Portal-Kunde in Gruppe" end
 if P.db.settings.waitPendingBeforePortal then
  local _,pending=P.InviteCounts(); if pending>0 then return nil,"Warte auf "..pending.." offene Einladung(en)" end
 end
 -- Let the previous portal's customers leave before opening the next route.
 if P.portalUntil and clock()<P.portalUntil then
  for _,q in pairs(P.served) do if q.city==P.portalCity and P.InParty(q) then return nil,"Vorherige Portal-Kunden noch in Gruppe" end end
 end
 local groups,order={},{}
 for _,q in ipairs(waiting) do
  local group=groups[q.city]
  if not group then group={items={},ready=true}; groups[q.city]=group; order[#order+1]=group end
  group.items[#group.items+1]=q
  local loc=P.Location(q)
  if loc=="far" or (loc=="unknown" and CheckInteractDistance) or (loc~="trade" and loc~="near" and loc~="unknown") then group.ready=false end
 end
 local best
 for _,group in ipairs(order) do
  if group.ready and (not best or (P.db.settings.smartGroups and #group.items>#best.items)) then best=group end
 end
 if not best then return nil,"Portal-Kunden außerhalb der Reichweite" end
 return best.items
end
function P.Finish(q,defer)
 if q.completed then return end
 q.completed=true; q.completedAt=now(); P.served[q.key]=q
 local c=P.db.customers[q.key]; if c then c.orders=(c.orders or 0)+1 end
 if P.AnalyticsFinish then P.AnalyticsFinish(q,now()) end
 if P.db.settings.cleanup and (q.invited or q.invitedByUs) and P.InParty(q) then
  P.departures[q.key]={key=q.key,name=q.name,readyAt=q.city and (P.portalUntil or clock()+60) or clock()}
 end
 local _,i=P.Find(q.key); if i then table.remove(P.queue,i) end
 P.Log("Abgeschlossen: "..q.name)
 if not defer then P.Pump() end
end
function P.PortalSucceeded(cast,guid)
 if not cast or not cast.batch or #cast.batch==0 then return P.Refresh() end
 if not blocked(guid) and type(guid)=="string" and guid~="" then
  if guid==P.lastPortalCastGUID then return P.Refresh() end
  P.lastPortalCastGUID=guid
 end
 P.portalUntil=clock()+P.db.settings.portalSeconds; P.portalCity=cast.batch[1].city
 local recorded=false
 for _,q in ipairs(cast.batch) do
  if P.Find(q.key)==q and not q.portalDone and P.Ready(q) and P.InParty(q) then
   q.portalDone=true
   P.Record(q,recorded and "portal_share" or "portal")
   recorded=true; P.Message(q,"portal"); P.Finish(q,true)
  end
 end
 if not recorded then
  -- Successful cast, but the group changed. Count the spell, not customers.
  local day=date("%Y-%m-%d",now()); local d=P.db
  d.totals.portals=d.totals.portals+1; d.days[day]=d.days[day] or {}; d.days[day].portals=(d.days[day].portals or 0)+1
  if P.AnalyticsPortal then P.AnalyticsPortal(P.portalCity,now()) end
  P.Log("Portal gewirkt; Kundenzuordnung nicht sicher.")
 end
 -- Even if one customer left the group before the event, this cast has
 -- already been counted. A later manual confirmation must not count it twice.
 for _,q in ipairs(cast.batch) do
  if P.Find(q.key)==q and q.city==P.portalCity then q.portalCastCounted=q.city end
 end
 P.Pump()
end

-- A normal action-bar portal may supply a spell-success event even though the
-- addon's secure action button was not used. Do not book anything until the
-- mage explicitly confirms a customer. The same cast can serve several.
function P.ObserveManualPortal(id,guid)
 if P.practice or blocked(id) then return end
 local city
 for _,c in ipairs(P.cities) do if c.spell==id then city=c.id; break end end
 if not city then return end
 if not blocked(guid) and type(guid)=="string" and guid~="" then
  if guid==P.lastPortalCastGUID then return end
  P.lastPortalCastGUID=guid
 end
 P.manualCastSerial=(P.manualCastSerial or 0)+1
 local token=not blocked(guid) and type(guid)=="string" and guid~="" and guid or (tostring(now())..":"..tostring(clock())..":"..P.manualCastSerial)
 local observed=false
 for _,q in ipairs(P.queue) do
  if q.city==city and not q.completed and P.InParty(q) then
   q.observedPortalId=token; q.observedPortalCity=city; q.portalCastCounted=nil
   observed=true
  end
 end
 if observed then
  -- Same protection as the secure action button, even if the player casts
  -- from the regular spell bar. A later manual confirmation books the cast.
  P.portalCity=city; P.portalUntil=clock()+P.db.settings.portalSeconds
  P.Refresh()
 end
end
function P.ManualComplete(q)
 if not q or P.practice or InCombatLockdown() or P.Find(q.key)~=q or q.completed then return false end
 if P.cast then P.Print("Bitte erst den laufenden Zauber abwarten."); return false end
 if P.trade and P.trade.q==q then P.Print("Bitte erst den laufenden Handel abschließen."); return false end
 if q.city then
  if not q.portalDone then
   local token=q.observedPortalCity==q.city and q.observedPortalId or nil
   local alreadyCounted=q.portalCastCounted==q.city
   q.portalDone=true
   P.Record(q,alreadyCounted and "portal_share_manual" or "portal_manual")
   if token then
    for _,other in ipairs(P.queue) do
     if other.observedPortalId==token and other.city==q.city then other.portalCastCounted=q.city end
    end
   end
  end
 else
  -- Manual completion alone does not assert an amount of gold or goods.
  P.Record(q,"manual_complete")
 end
 q.manualCompleted=true
 if P.Pending(q) then P.cancelledInvites[q.key]=q end
 P.Finish(q)
 return true
end
function P.CleanupCandidate()
 if not P.db.settings.cleanup or IsInRaid() or not UnitIsGroupLeader("player") then return nil end
 for _,q in pairs(P.departures) do
  if P.InParty(q) and (P.Location(q)=="far" or clock()>=q.readyAt) then return q end
 end
end
function P.TradeCustomer(key)
 if not key then return nil end
 local q=P.Find(key); if q and P.BatchContains(q) then return q end
 q=P.served[key]; if q and now()-q.completedAt<=120 then return q end
end
function P.TradeShow()
 if not P.CanWork() or P.practice then return end
 local n=TradeFrameRecipientNameText and TradeFrameRecipientNameText:GetText()
 if not clean(n) then n=P.UnitFull("NPC") end
 -- No incoming-request-only fallback: another trade could have opened meanwhile.
 local key=P.PlayerKey(n); local q=P.TradeCustomer(key)
 if not q then P.trade=nil; P.Log("Fremder Handel: nicht zugeordnet: "..tostring(n)); return P.Refresh() end
 P.trade={q=q,opened=clock(),closed=false}; P.incoming=nil; P.Refresh()
end
local function bagPlan(q,kind,need,offer)
 if need<=0 or not C_Container or not C_Container.GetContainerItemInfo or not C_Container.GetContainerNumSlots or not ClickTradeButton or not GetCursorInfo or GetCursorInfo() then return nil end
 local unit=P.UnitFor(q); local level=unit and UnitLevel and UnitLevel(unit)
 if blocked(level) or not level or level<1 then return nil end
 local target
 for i=1,6 do if not GetTradePlayerItemLink(i) then target=i; break end end
 if not target then return nil end
 local ranks=P.products[kind]
 local req={1,5,15,25,35,45,55}
 for r=#ranks,1,-1 do
  if level>=req[r] then
   for bag=0,4 do
    for slot=1,C_Container.GetContainerNumSlots(bag) or 0 do
     local info=C_Container.GetContainerItemInfo(bag,slot)
     if info and not blocked(info.itemID) and not blocked(info.stackCount) and not blocked(info.isLocked) and info.itemID==ranks[r][2] and not info.isLocked and info.stackCount and info.stackCount>0 then
      local count=math.min(need,info.stackCount)
      if (count==info.stackCount and C_Container.PickupContainerItem) or (count<info.stackCount and C_Container.SplitContainerItem) then
       return {bag=bag,slot=slot,id=info.itemID,count=count,total=info.stackCount,target=target,kind=kind}
      end
     end
    end
   end
  end
 end
end
function P.FillPlan(q,o)
 if not P.db.settings.fillTrade or not q or not o or o.other or o.outgoing~=0 or o.slots>=6 then return nil end
 return bagPlan(q,"water",q.water-q.deliveredWater-o.water,o) or bagPlan(q,"food",q.food-q.deliveredFood-o.food,o)
end
function P.FillTrade(q)
 local t=P.trade
 if not t or t.closed or t.q~=q or t.confirmed then return end
 local plan=P.FillPlan(q,P.ReadOffer()); if not plan then return end
 local ok
 if plan.count<plan.total then ok=pcall(C_Container.SplitContainerItem,plan.bag,plan.slot,plan.count)
 else ok=pcall(C_Container.PickupContainerItem,plan.bag,plan.slot) end
 local kind,id=GetCursorInfo()
 if ok and not blocked(kind) and not blocked(id) and kind=="item" and id==plan.id and P.trade==t and not t.closed and not GetTradePlayerItemLink(plan.target) then
  ok=pcall(ClickTradeButton,plan.target)
 else ok=false end
 local leftover=GetCursorInfo()
 if leftover and ClearCursor then ClearCursor() end
 if leftover then ok=false end
 if ok and C_Timer and C_Timer.After then
  C_Timer.After(.25,function()
   if P.trade~=t or t.closed then return end
   local link=GetTradePlayerItemLink(plan.target)
   local _,_,qty=GetTradePlayerItemInfo(plan.target)
   if not link or blocked(link) or tonumber(link:match("item:(%d+)"))~=plan.id or blocked(qty) or qty~=plan.count then
    P.db.settings.fillTrade=false; P.Log("Warenablage nicht bestätigt; manuell fortfahren."); P.Refresh()
   end
  end)
 end
 if not ok then P.Log("Warenablage nicht bestätigt; bitte manuell einlegen."); P.Print("Wasser/Brot bitte manuell einlegen."); P.db.settings.fillTrade=false end
 P.Refresh()
end
function P.SpellUsable(id)
 local f=(C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
 if not f then return true end
 local ok,a,b=pcall(f,id)
 if not ok or blocked(a) or blocked(b) then return true end
 if a then return true end
 return false,b and "Nicht genug Mana" or "Zauber nicht bereit"
end
function P.RuneCount()
 local f=(C_Item and C_Item.GetItemCount) or GetItemCount
 return f and f(17032) or 0
end
function P.StockStatus()
 local s=P.db.settings; local w,f,r=P.Stock("water"),P.Stock("food"),P.RuneCount()
 local needW,needF=0,0; local routes={}
 for _,q in ipairs(P.queue) do
  if not q.completed and not q.inviteFailed then
   needW=needW+math.max(0,q.water-q.deliveredWater); needF=needF+math.max(0,q.food-q.deliveredFood)
   if q.city then routes[q.city]=true end
  end
 end
 local routeCount=0; for _ in pairs(routes) do routeCount=routeCount+1 end
 local wGoal=s.services.water and math.max(s.stockWater,needW) or needW
 local fGoal=s.services.food and math.max(s.stockFood,needF) or needF
 local rGoal=s.services.portal and math.max(s.stockRunes,routeCount) or 0
 local free=s.reagentMode=="free"
 local runeLow=not free and s.reagentWarning and r<rGoal
 return {water=w,food=f,runes=r,needWater=needW,needFood=needF,routes=routeCount,goalWater=wGoal,goalFood=fGoal,goalRunes=rGoal,waterLow=w<wGoal,foodLow=f<fGoal,runeLow=runeLow,free=free}
end
function P.PortalReagentText()
 if P.db.settings.reagentMode=="free" then return "Runen: frei (manuell)" end
 local n=P.RuneCount()
 if n>0 then return "Runen: "..n end
 for _,c in ipairs(P.cities) do
  if P.Known(c.spell) and P.SpellUsable(c.spell) then return "Runen: 0 · Zauber nutzbar" end
 end
 return "Runen: 0"
end
function P.AdvertRemaining()
 return math.max(0,math.ceil(math.max(30,P.db.settings.advertInterval)-(clock()-P.lastAdvert)))
end
function P.AdvertReady()
 return P.AdvertRemaining()==0
end
function P.RestoreAdvert()
 local key=P.PlayerKey(P.UnitFull("player"))
 local stamp=key and P.db.lastAdverts[key]
 if type(stamp)=="number" then P.lastAdvert=clock()-math.max(0,now()-stamp) end
end
function P.AdvertProfiles()
 local s=P.db.settings
 local defaults={
   {name="Standard",text=s.advertText,channel=s.advertChannel},
   {name="Portale",text="Mage in {location}: {portals} | {prices} /w me!",channel=s.advertChannel},
   {name="Vorrat",text="Mage in {location}: {services} | Wasser {water}, Brot {food} /w me!",channel=s.advertChannel}}
 if type(s.advertProfiles)~="table" then s.advertProfiles={} end
 for i,d in ipairs(defaults) do
  if type(s.advertProfiles[i])~="table" then s.advertProfiles[i]=d end
  local x=s.advertProfiles[i]; for k,v in pairs(d) do if type(x[k])~=type(v) then x[k]=v end end
 end
 s.advertProfile=math.max(1,math.min(3,math.floor(s.advertProfile or 1)))
 local current=s.advertProfiles[s.advertProfile]
 current.text=s.advertText; current.channel=s.advertChannel
 return s.advertProfiles
end
function P.SelectAdvertProfile(index)
 local s=P.db.settings; local list=P.AdvertProfiles()
 if not list[index] then return false end
 s.advertProfile=index; s.advertText=list[index].text; s.advertChannel=list[index].channel
 P.Refresh(); return true
end
function P.AdvertProfileName()
 local list=P.AdvertProfiles(); return list[P.db.settings.advertProfile].name
end
function P.Advertise()
 if not P.CanWork() or P.practice then P.Print("Dienst zuerst starten (außerhalb von AFK / Kampf)."); return false end
 if not P.AdvertReady() then P.Print("Werbung erneut in "..P.AdvertRemaining().." Sekunden."); return false end
 local s=P.db.settings; local text=s.advertText
 local cities,prices,services={},{},{}
 for _,c in ipairs(P.cities) do
  if s.services.portal and c.faction==UnitFactionGroup("player") and P.Known(c.spell) and c.id~=P.LocalCity() then
   cities[#cities+1]=P.CityName(c.id)
   prices[#prices+1]=P.CityName(c.id).." "..P.Money(math.floor((s.prices[c.id] or 0)*100+.5))
  end
 end
 if #cities>0 then services[#services+1]="Portale" end
 if s.services.water then services[#services+1]="Wasser" end
 if s.services.food then services[#services+1]="Brot" end
 local values={location=P.LocationName(),portals=table.concat(cities,", "),water=tostring(P.Stock("water")),food=tostring(P.Stock("food")),runes=tostring(P.RuneCount()),services=table.concat(services,", "),prices=s.priceMode=="tip" and "Trinkgeld freiwillig" or table.concat(prices,", ")}
 local msg=text:gsub("{([%w_]+)}",function(k)return values[k] or "{"..k.."}" end)
 if not msg:match("%S") or #msg>255 then P.Print("Werbetext leer oder zu lang."); return false end
 local index=math.floor(s.advertChannel)
 local channel,name=GetChannelName(index)
 if not channel or channel==0 then P.Print("Werbekanal ist nicht beigetreten."); return false end
 local fn=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
 if not fn then P.Print("Chat-API nicht verfügbar."); return false end
 P.lastAdvert=clock()
 local key=P.PlayerKey(P.UnitFull("player"))
 if key then P.db.lastAdverts[key]=now() end
 local ok,err=pcall(fn,msg,"CHANNEL",nil,channel)
 if not ok then P.Log("Werbung: "..tostring(err)); P.Print("Werbung blockiert; manuell schreiben.") end
 P.Refresh()
 return ok
end
function P.Action()
 if P.practice then return "practice",P.practiceStage==1 and "Übung: Handel bestätigen" or P.practiceStage==2 and "Übung: Portal wirken" or "Übung neu starten" end
 if not P.CanWork() then return "none","Pausiert" end
 if P.cast then return "none","Zauber läuft …" end
 local q=P.Current()
 if P.trade and not P.trade.closed then
  if P.trade.confirmed then return "none","Warte auf Handelspartner" end
  local o=P.ReadOffer(); local plan=P.FillPlan(q,o)
  if plan then return "fill",(plan.kind=="water" and "Wasser" or "Brot").." einlegen ("..plan.count..")" end
  local ok,why=P.TradeAllowed(q,o)
  if ok then return "accept","Handel bestätigen" end
  return "none",why
 end
 if TradeFrame and TradeFrame:IsShown() then return "none","Handel manuell prüfen" end
 for _,v in ipairs(P.queue) do if P.HasObservedPortal(v) then return "confirmPortal","Portal bestätigen · "..v.name end end
 if P.CleanupCandidate() then return "cleanup","Bedienten Kunden entfernen" end
 if q and P.InParty(q) and P.Location(q)=="trade" then
  if q.deliveredWater<q.water and P.Stock("water")<q.water-q.deliveredWater then local id=P.Highest("water"); if id then return "conjure","Wasser herbeizaubern",id end end
  if q.deliveredFood<q.food and P.Stock("food")<q.food-q.deliveredFood then local id=P.Highest("food"); if id then return "conjure","Brot herbeizaubern",id end end
  if not P.Ready(q) then return "trade","Handel öffnen" end
 end
 local group,portalReason=P.PortalBatch()
 if group then
  local id=P.byCity[group[1].city].spell
  local usable,why=P.SpellUsable(id)
  if not usable then return "none",why end
  if P.Known(id) then return "portal",P.CityName(group[1].city).." · Portal ("..#group.." Kunden)",id end
  return "none","Portal nicht gelernt"
 end
 if q then
  if P.NextInvite(true) then return "invite","Kunden einladen" end
  if P.portalUntil and clock()<P.portalUntil then return "none","Portal offen · "..math.ceil(P.portalUntil-clock()).."s" end
  if P.InParty(q) and not P.Ready(q) and P.Location(q)=="unknown" then
   return "trade","Handel öffnen (Distanz prüfen)"
  end
  if P.InParty(q) and P.Ready(q) and not q.city then return "finish","Auftrag abschließen" end
  local _,pending=P.InviteCounts()
  if pending>0 then return "none","Warte auf "..pending.." offene Einladung(en)" end
  return "none",P.InParty(q) and (P.Ready(q) and (portalReason or "Warte auf Zahlung / Reichweite") or "Warte auf Kunde / Reichweite") or "Warte auf Anfrage / Kunde"
 end
 local s=P.db.settings
 if s.autoStock then
  for _,kind in ipairs({"water","food"}) do
   local goal=kind=="water" and s.stockWater or s.stockFood
   if s.services[kind] and P.Stock(kind)<goal then
    local id=P.Highest(kind); if id and P.SpellUsable(id) then return "conjure",kind=="water" and "Wasservorrat auffüllen" or "Brotvorrat auffüllen",id end
   end
  end
 end
 if s.advertOnKey and P.AdvertReady() then return "advert","Service bewerben" end
 return "none","Warte auf Anfragen"
end
function P.ManualAction(kind)
 local current=P.Action()
 if current~=kind then return end
 if kind=="practice" then return P.PracticeStep() end
 if not P.CanWork() then return end
 local q=P.Current()
 if kind=="invite" then
  local nextOrder=P.NextInvite(true); if nextOrder then P.Invite(nextOrder,true) end
 elseif kind=="accept" then
  local ok=P.TradeAllowed(q,P.ReadOffer()); if ok and AcceptTrade then
   -- Keep a candidate snapshot from this actual click; a success event is still required.
   if P.trade then P.trade.confirmed=P.ReadOffer() end
   local success=pcall(AcceptTrade)
   if not success then if P.trade then P.trade.confirmed=nil end; P.Log("AcceptTrade blockiert"); P.Print("Bitte normalen Handel-Knopf verwenden.") end
  end
 elseif kind=="fill" then P.FillTrade(q)
 elseif kind=="trade" then
  local unit=P.UnitFor(q)
  if unit and InitiateTrade then local ok=pcall(InitiateTrade,unit); if not ok then P.Print("Bitte Handel direkt beim Spieler öffnen.") end end
 elseif kind=="confirmPortal" then
  for _,v in ipairs(P.queue) do if P.HasObservedPortal(v) then P.ManualComplete(v); break end end
 elseif kind=="finish" then P.Finish(q)
 elseif kind=="advert" then P.Advertise()
 elseif kind=="cleanup" then
  local member=P.CleanupCandidate()
  local fn=(C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
  if member and fn then
   local ok=pcall(fn,member.name); if not ok then P.Print("Bitte Kunden manuell aus Gruppe entfernen.") end
  end
 end
 P.Refresh()
end
function P.StartPractice()
 if InCombatLockdown() then return end
 P.SetActive(false); P.practice=true; P.practiceStage=1
 P.practiceOrder={name="Testkunde",key="practice",city=UnitFactionGroup("player")=="Horde" and "uc" or "sw",water=0,food=0,paid=0,deliveredWater=0,deliveredFood=0,status="Übung (keine echten Aktionen)",sent={}}
 P.Refresh()
end
function P.PracticeStep()
 if not P.practice then return end
 if P.practiceStage==1 then P.practiceOrder.paid=math.max(P.Price(P.practiceOrder),5000); P.practiceStage=2
 elseif P.practiceStage==2 then P.practiceStage=3; P.practiceOrder.status="Übung abgeschlossen"
 else P.practiceStage=1; P.practiceOrder.paid=0; P.practiceOrder.status="Übung (keine echten Aktionen)" end
 P.Refresh()
end
function P.StopPractice() P.practice=false; P.practiceOrder=nil; P.Refresh() end
function P.SaveQueue()
 if P.SyncExport then local ok,err=pcall(P.SyncExport); if not ok then P.Log("Sync-Export: "..tostring(err)) end end
 local key=P.PlayerKey(P.UnitFull("player")); if not key then return end
 P.db.safety=P.db.safety or {}
 local safety={at=now(),portalCity=P.portalCity,portalRemaining=math.max(0,(P.portalUntil or clock())-clock()),served={},departures={},cancelled={}}
 for k,q in pairs(P.served) do if q.completedAt and now()-q.completedAt<=120 then safety.served[k]=q end end
 for k,q in pairs(P.departures) do safety.departures[k]={key=k,name=q.name,remaining=math.max(0,q.readyAt-clock())} end
 for k,q in pairs(P.cancelledInvites) do if P.Pending(q) then safety.cancelled[k]={key=k,name=q.name,remaining=math.max(0,65-(clock()-q.invitedAt))} end end
 P.db.safety[key]=safety
 -- Do not overwrite an unused recovery snapshot with an empty queue.
 if #P.queue==0 and P.db.resume[key] then return end
 local saved={}
 local previous=P.Recoverable()
 for _,old in ipairs(previous) do if P.HasSettlement(old) and not P.Find(old.key) then old.resumePending=0; saved[#saved+1]=old end end
 for _,q in ipairs(P.queue) do
  local copy={}; for k,v in pairs(q) do copy[k]=v end
  copy.resumePending=P.Pending(q) and math.max(0,65-(clock()-q.invitedAt)) or 0
  saved[#saved+1]=copy
 end
 P.db.resume[key]={at=now(),queue=saved,sessionCopper=P.sessionCopper,sessionSeconds=P.SessionSeconds()}
end
function P.Recoverable()
 local key=P.PlayerKey(P.UnitFull("player")); local r=key and P.db.resume[key]
 local out={}; if not r or type(r.at)~="number" or now()<r.at then return out,key,r end
 for _,q in ipairs(r.queue or {}) do
  if type(q)=="table" and q.key and not q.completed and (P.HasSettlement(q) or now()-r.at<=300) and (P.HasSettlement(q) or not P.db.blacklist[q.key]) then out[#out+1]=q end
 end
 return out,key,r
end
function P.ResumeQueue()
 local orders,key,r=P.Recoverable()
 if #orders==0 then P.Print("Keine wiederherstellbare Warteschlange vorhanden."); return end
 if #P.queue>0 then P.Print("Aktuelle Warteschlange nicht leer."); return end
 if P.active then P.SetActive(false) end
 for _,q in ipairs(orders) do
  q.sent=q.sent or {}; q.created=now(); q.status="Wiederhergestellt"
  local remaining=(q.resumePending or 0)-(now()-r.at)
  q.joined=P.InParty(q)
  q.invited=not q.joined and remaining>0
  q.invitedAt=q.invited and (clock()-(65-remaining)) or nil
  if not q.invited and not q.joined then q.inviteFailed=false; q.failureAt=nil end
  q.resumePending=nil
  if q.quoteCopper==nil then P.Quote(q) end
  P.queue[#P.queue+1]=q
 end
 P.sessionCopper=r.sessionCopper or 0; P.sessionWorkSeconds=r.sessionSeconds or 0; P.sessionWorkAt=nil; P.db.resume[key]=nil
 P.Refresh()
end
function P.RestoreSafety()
 local key=P.PlayerKey(P.UnitFull("player")); local all=P.db.safety
 local r=key and all and all[key]; if not r then return end
 all[key]=nil
 local age=now()-(r.at or 0); if age<0 or age>120 then return end
 local remaining=(r.portalRemaining or 0)-age
 if remaining>0 and P.byCity[r.portalCity] then P.portalCity=r.portalCity; P.portalUntil=clock()+math.min(remaining,120) end
 for k,q in pairs(r.served or {}) do if q.completedAt and now()-q.completedAt<=120 then P.served[k]=q end end
 for k,q in pairs(r.departures or {}) do if P.InParty(q) then q.readyAt=clock()+math.max(0,(q.remaining or 0)-age); P.departures[k]=q end end
 for k,q in pairs(r.cancelled or {}) do
  local t=(q.remaining or 0)-age
  if t>0 and t<=65 then q.invited=true; q.invitedAt=clock()-(65-t); P.cancelledInvites[k]=q end
 end
end
function P.Init()
 OnePullPortalDB=P.Fill(OnePullPortalDB,P.Defaults()); P.db=OnePullPortalDB; P.Migrate(); P.RestoreSafety(); P.RestoreAdvert(); if P.LoadCommunity then local ok,err=pcall(P.LoadCommunity); if not ok then P.Log("Community-Import: "..tostring(err)) end; ok,err=pcall(P.SyncExport); if not ok then P.Log("Sync-Export: "..tostring(err)) end end
 P.BuildUI(); P.Print("Bereit. /opp öffnet das Menü. Start aktiviert den Dienst.")
 local orders,key,r=P.Recoverable()
 if #orders==0 and r then P.db.resume[key]=nil end
 if #orders>0 then
  if P.db.settings.autoRestore then P.ResumeQueue(); P.Print(#orders.." Aufträge wiederhergestellt. Dienst bleibt pausiert.")
  else P.Print(#orders.." gespeicherte Aufträge. /opp resume stellt sie wieder her (Dienst bleibt aus).") end
 end
end
