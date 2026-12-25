local _, P = ...
P.queue={}; P.active=false; P.lastInvite=0; P.sessionStart=0; P.sessionCopper=0; P.debugLines={}
P.chatStats={received=0,monitored=0,matched=0,queued=0,reasons={}}
local function now() return time() end
local function clock() return GetTime() end
local function later(delay,fn) if C_Timer and C_Timer.After then C_Timer.After(delay,fn) end end
local function isCombat() return InCombatLockdown and InCombatLockdown() end
local function blocked(v) return issecretvalue and issecretvalue(v) end
function P.Log(s)
 table.insert(P.debugLines,1,date("%H:%M:%S").." "..tostring(s))
 if #P.debugLines>60 then table.remove(P.debugLines) end
end
function P.Print(s) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffb99affOne Pull Portal|r: "..s) end end
function P.Refresh()
 if not P.Draw or isCombat() then return end
 local ok,err=pcall(P.Draw)
 if not ok then
  err=tostring(err)
  if P.lastUIError~=err then P.Log("Menüfehler: "..err); P.Print("Menüfehler erkannt. /opp status zeigt Details.") end
  P.lastUIError=err
 end
end
local function readable(v)
 if blocked(v) then return nil end
 return v
end
-- arg7 is the zone channel ID, arg8 the visible channel number, arg9 the base name.
-- Forever's localized numbered trade channels may have a different zone ID.
function P.ChannelKind(zoneID,index,base,display)
 zoneID,index,base,display=readable(zoneID),readable(index),readable(base),readable(display)
 local function named(v)
  if type(v)~="string" or v=="" then return nil end
  local n=P.Normalize(v):gsub("^%s*%d+%s+"," ")
  for _,prefix in ipairs({"handel","trade","commerce","comercio","commercio","торговля","handlowy","comércio"}) do
   if n:sub(1,#prefix+2)==" "..prefix.." " then return "trade" end
  end
  for _,prefix in ipairs({"allgemein","general","général","generale","общий","ogólny","geral"}) do
   if n:sub(1,#prefix+2)==" "..prefix.." " then return "general" end
  end
 end
 local kind=named(base) or named(display)
 if kind then return kind end
 if zoneID==2 then return "trade" end
 if zoneID==1 then return "general" end
 -- Only use the index when the client supplies no usable channel name/zone ID.
 if (zoneID==nil or zoneID==0) and (base==nil or base=="") and (display==nil or display=="") then
  if index==2 then return "trade" end
  if index==1 then return "general" end
 end
end
function P.HandleChat(event,...)
 local stats=P.chatStats
 stats.received=stats.received+1
 local raw,name,_,display,_,_,zoneID,index,base=...
 local kind
 if event=="CHAT_MSG_CHANNEL" then
  kind=P.ChannelKind(zoneID,index,base,display)
  stats.lastChannel=tostring(readable(display) or readable(base) or "?").." (ID "..tostring(readable(zoneID) or "?")..", Nr. "..tostring(readable(index) or "?")..")"
 else
  kind=event=="CHAT_MSG_WHISPER" and "whisper" or event=="CHAT_MSG_SAY" and "say" or "yell"
 end
 stats.lastSource=kind or "Sonstiger Kanal"
 local function note(reason)
  stats.lastReason=reason; stats.reasons[reason]=(stats.reasons[reason] or 0)+1
 end
 if not kind or not P.db.settings.channels[kind] then note("Kanal nicht aktiviert"); return end
 stats.monitored=stats.monitored+1
 local ok,accepted,reason=pcall(P.NewOrder,raw,name,kind=="whisper",kind=="general" or kind=="say" or kind=="yell")
 if not ok then
  local err=tostring(accepted)
  if stats.lastError~=err then P.Log("Chatfehler: "..err); P.Print("Chatfehler erkannt. Bitte /opp status eingeben.") end
  stats.lastError=err; note("Lua-Fehler"); return
 end
 note(reason or (accepted and "Erkannt" or "Keine Anfrage"))
end
function P.ScannerStatus()
 local s=P.db.settings; local stats=P.chatStats
 local state=not P.active and "PAUSE" or P.practice and "ÜBUNG" or isCombat() and "KAMPF" or not P.CanWork() and "AFK-PAUSE" or "AKTIV"
 local channels={}; for _,kind in ipairs({"trade","general","whisper","say","yell"}) do if s.channels[kind] then channels[#channels+1]=kind end end
 P.Print("v"..P.version.." | "..state.." | Kanäle: "..table.concat(channels,", ").." | Auto-Invite: "..(s.autoInvite and "an" or "aus"))
 P.Print("Chat empfangen: "..stats.received.." | überwacht: "..stats.monitored.." | erkannt: "..stats.matched.." | neu: "..stats.queued)
 P.Print("Letzter Kanal: "..(stats.lastChannel or "—").." | Letzter Grund: "..(stats.lastReason or "Noch kein Chat").." ("..(stats.lastSource or "—")..")")
 local reasons={}; for reason,count in pairs(stats.reasons) do reasons[#reasons+1]=reason..": "..count end
 table.sort(reasons); if #reasons>0 then P.Print("Ergebnisse: "..table.concat(reasons," | ")) end
 if stats.lastError then P.Print("Letzter Chatfehler: "..stats.lastError) end
 if P.lastUIError then P.Print("Letzter Menüfehler: "..P.lastUIError) end
end
function P.Known(id)
 if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(id) end
 return IsSpellKnown and IsSpellKnown(id) or false
end
function P.Find(key) for i,q in ipairs(P.queue) do if q.key==key then return q,i end end end
function P.OrderText(q)
 local a={}
 if q.city then a[#a+1]=P.CityName(q.city) end
 if q.water>0 then a[#a+1]=q.water.." Wasser" end
 if q.food>0 then a[#a+1]=q.food.." Brot" end
 return table.concat(a," + ")
end
function P.QuoteValues(q)
 local s=P.db.settings
 if s.priceMode=="tip" or (s.allowFriendsFree and P.db.friends and P.db.friends[q.key]) then return 0,0,0 end
 local base=math.max(0,math.floor(((q.city and s.prices[q.city] or 0)+(s.prices.water or 0)*math.ceil(q.water/20)+(s.prices.food or 0)*math.ceil(q.food/20))*100+0.5))
 local customer=P.db.customers[q.key]; local discount=0
 if s.loyaltyDiscount and customer and (customer.orders or 0)>=math.max(1,s.loyaltyOrders) then discount=math.max(0,math.min(100,s.loyaltyPercent)) end
 return math.max(0,base-math.floor(base*discount/100+.5)),base,discount
end
function P.LivePrice(q)
 local price=P.QuoteValues(q); return price
end
-- A quoted order is a contract; settings changes affect future orders only.
function P.Price(q)
 if type(q.quoteCopper)=="number" and q.quoteCopper>=0 then return q.quoteCopper end
 return P.LivePrice(q)
end
function P.Quote(q)
 q.quoteCopper,q.quoteOriginal,q.quoteDiscount=P.QuoteValues(q)
 q.quoteMode=P.db.settings.priceMode
end
function P.HasSettlement(q)
 return q and ((q.paid or 0)>0 or (q.deliveredWater or 0)>0 or (q.deliveredFood or 0)>0)
end
function P.OrderBusy(q)
 if P.trade and P.trade.q==q then return true end
 if P.cast then
  for _,customer in ipairs(P.cast.batch or {}) do if customer==q then return true end end
  if P.cast.q==q then return true end
 end
 return false
end
function P.CanWork()
 return P.active and not isCombat() and not (P.db.settings.pauseAFK and UnitIsAFK and UnitIsAFK("player"))
end
function P.Message(q,kind)
 if not P.CanWork() or P.practice or not P.db.settings.notify[kind] or not q or q.sent[kind] then return end
 if not P.CanWhisper(q) then return end
 local lang=P.db.settings.templates[q.lang] or P.db.settings.templates.en
 local tpl=lang[kind] or ""; if tpl=="" then return end
 local loc=P.localized[q.lang] or P.localized.en
 local parts={}
 if q.city then parts[#parts+1]=loc[q.city] end
 if q.water>0 then parts[#parts+1]=q.water.." "..loc.water end
 if q.food>0 then parts[#parts+1]=q.food.." "..loc.food end
 local vars={name=q.name,location=P.LocationName(),city=q.city and loc[q.city] or "",price=(q.quoteMode or P.db.settings.priceMode)=="tip" and loc.tip or P.Money(P.Price(q)),amount=P.Money(q.paid),quantity=tostring(q.water+q.food),order=table.concat(parts," + "),water=tostring(q.water),food=tostring(q.food)}
 local msg=tpl:gsub("{([%w_]+)}",function(k)return vars[k] or "{"..k.."}" end)
 if #msg>255 then P.Log("Nachricht zu lang: "..kind); return end
 local fn=(C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
 if fn then
  q.sent[kind]=true; P.WhisperSent(q)
  local ok,err=pcall(fn,msg,"WHISPER",nil,q.name)
  if not ok then P.Log("Whisper blockiert: "..tostring(err)) end
 end
end
function P.Record(q,kind,copper,water,food)
 local d=P.db; local t=now(); local day=date("%Y-%m-%d",t)
 local c=d.customers[q.key] or {name=q.name,paid=0,portals=0,water=0,food=0,trades=0,orders=0}
 d.customers[q.key]=c; c.last=t
 c.paid=c.paid+(copper or 0); c.water=c.water+(water or 0); c.food=c.food+(food or 0)
 local p=(kind=="portal" or kind=="portal_manual") and 1 or 0; local tr=kind=="trade" and 1 or 0
 c.portals=c.portals+p+((kind=="portal_share" or kind=="portal_share_manual") and 1 or 0); c.trades=c.trades+tr
 local delta={copper=copper or 0,water=water or 0,food=food or 0,portals=p,trades=tr}
 d.days[day]=d.days[day] or {copper=0,water=0,food=0,portals=0,trades=0}
 for k,v in pairs(delta) do d.totals[k]=(d.totals[k] or 0)+v; d.days[day][k]=(d.days[day][k] or 0)+v end
 if P.AnalyticsRecord then P.AnalyticsRecord(q,kind,delta.copper,t) end
 P.sessionCopper=P.sessionCopper+delta.copper
 table.insert(d.history,1,{time=t,key=q.key,name=q.name,kind=kind,city=q.city,copper=delta.copper,water=delta.water,food=delta.food})
 if #d.history>500 then table.remove(d.history) end
end
function P.Remove(q,black,reason,confirmed)
 if not q or P.practice or P.Find(q.key)~=q then return false,"Auftrag nicht mehr vorhanden" end
 if P.OrderBusy(q) then return false,"Erst Handel / Zauber abschließen." end
 if P.HasSettlement(q) and not confirmed then return false,"Auftrag bereits teilweise oder vollständig bezahlt / beliefert." end
 if black then P.db.blacklist[q.key]={name=q.name,reason=reason or "",time=now(),source="local"} end
 if P.Pending(q) then P.cancelledInvites[q.key]=q end
 local _,i=P.Find(q.key); if i then table.remove(P.queue,i) end
 if P.HasSettlement(q) then P.Log("Bezahlten / belieferten Auftrag manuell verworfen: "..q.name) end
 -- No automatic kick and no alteration of a running trade.
 P.Pump()
 return true
end
function P.Highest(kind)
 local list=P.products[kind]
 for i=#list,1,-1 do if P.Known(list[i][1]) then return list[i][1],list[i][2] end end
end
function P.Stock(kind)
 local count=0
 local f=(C_Item and C_Item.GetItemCount) or GetItemCount
 if f then for _,r in ipairs(P.products[kind]) do count=count+(f(r[2]) or 0) end end
 return count
end
local function amount(fn) local n=fn and fn(); if blocked(n) or type(n)~="number" or n<0 or n~=math.floor(n) then return nil end return n end
function P.ReadOffer()
 local t=P.trade; if not t or t.closed then return nil end
 local received=amount(GetTargetTradeMoney or GetTradeTargetMoney); local outgoing=amount(GetPlayerTradeMoney)
 if received==nil or outgoing==nil then return nil end
 local w,f,other,slots=0,0,false,0
 for i=1,6 do
  local link=GetTradePlayerItemLink and GetTradePlayerItemLink(i)
  if blocked(link) then return nil end
  if link then
   if type(link)~="string" or not GetTradePlayerItemInfo then return nil end
   slots=slots+1
   local id=tonumber(link:match("item:(%d+)"))
   local _,_,qty=GetTradePlayerItemInfo(i)
   if blocked(qty) or type(qty)~="number" or qty<=0 or qty~=math.floor(qty) then return nil end
   local kind=P.itemKinds[id]
   if kind=="water" then w=w+qty elseif kind=="food" then f=f+qty else other=true end
  end
  local target=GetTradeTargetItemLink and GetTradeTargetItemLink(i)
  if blocked(target) then return nil end
  if target then other=true end
 end
 local enchantPlayer=GetTradePlayerItemLink and GetTradePlayerItemLink(7)
 local enchantTarget=GetTradeTargetItemLink and GetTradeTargetItemLink(7)
 if blocked(enchantPlayer) or blocked(enchantTarget) then return nil end
 if enchantPlayer or enchantTarget then other=true end
 return {copper=received,outgoing=outgoing,water=w,food=f,other=other,slots=slots}
end
function P.TradeAllowed(q,o)
 if not q or not o or o.outgoing~=0 or o.other then return false,"Handel manuell prüfen" end
 if o.water>math.max(0,q.water-q.deliveredWater) or o.food>math.max(0,q.food-q.deliveredFood) then return false,"Zu viele Gegenstände" end
 if q.paid+o.copper<P.Price(q) then return false,"Preis noch nicht erreicht" end
 if not q.city and o.water==0 and o.food==0 and o.copper==0 then return false,"Waren / Zahlung fehlen" end
 if q.city and o.water==0 and o.food==0 and o.copper==0 and P.Price(q)>q.paid then return false,"Zahlung fehlt" end
 return true
end
function P.TradeAcceptUpdate(a,b)
 if not P.trade or P.trade.closed then return end
 -- The success event confirms both players actually completed the trade.
 -- Preserve the last offer accepted by us; any offer change clears it.
 if not blocked(a) and (a==1 or a==true) then
  P.trade.confirmed=P.ReadOffer()
 else P.trade.confirmed=nil end
 P.Refresh()
end
function P.TradeSuccess()
 local t=P.trade
 if not t or t.done then return end
 if not t.confirmed then P.Log("Handel abgeschlossen, aber Angebot nicht sicher erfasst; nicht verbucht."); P.trade=nil; return P.Refresh() end
 local q=t.q; local o=t.confirmed
 if P.TradeCustomer(q.key)~=q or o.outgoing~=0 or o.other then P.Log("Handel nicht automatisch verbucht: unklare Waren"); P.trade=nil; return P.Refresh() end
 t.done=true; P.trade=nil
 q.paid=q.paid+o.copper; q.deliveredWater=q.deliveredWater+o.water; q.deliveredFood=q.deliveredFood+o.food
 P.Record(q,"trade",o.copper,o.water,o.food)
 if o.copper>0 then P.Message(q,"paid") end
 if q.deliveredWater>=q.water and q.deliveredFood>=q.food and (q.water>0 or q.food>0) then P.Message(q,"supplies") end
 if not q.city and q.deliveredWater>=q.water and q.deliveredFood>=q.food and q.paid>=P.Price(q) then P.Finish(q) else P.Pump() end
end
function P.SessionTick()
 local t=clock()
 if P.sessionWorkAt then local dt=math.max(0,t-P.sessionWorkAt); P.sessionWorkSeconds=(P.sessionWorkSeconds or 0)+dt; if P.AnalyticsWork then P.AnalyticsWork(dt,now()) end end
 P.sessionWorkAt=P.CanWork() and not P.practice and t or nil
end
function P.SessionSeconds()
 return (P.sessionWorkSeconds or 0)+(P.sessionWorkAt and math.max(0,clock()-P.sessionWorkAt) or 0)
end
function P.SetActive(v)
 if isCombat() then P.Print("Erst nach dem Kampf ändern."); return end
 local _,class=UnitClass("player")
 if v and class~="MAGE" then P.Print("Nur für Magier."); return end
 if v and P.practice then P.StopPractice() end
 P.active=v; if v and P.sessionStart==0 then P.sessionStart=clock() end; P.SessionTick()
 if P.UpdateBinding then P.UpdateBinding() end
 P.Pump()
end
local E=CreateFrame("Frame")
for _,e in ipairs({"PLAYER_LOGIN","PLAYER_LOGOUT","CHAT_MSG_SYSTEM","UI_ERROR_MESSAGE","CHAT_MSG_CHANNEL","CHAT_MSG_WHISPER","CHAT_MSG_SAY","CHAT_MSG_YELL","GROUP_ROSTER_UPDATE","TRADE_REQUEST","TRADE_SHOW","TRADE_ACCEPT_UPDATE","TRADE_MONEY_CHANGED","TRADE_PLAYER_ITEM_CHANGED","TRADE_TARGET_ITEM_CHANGED","TRADE_CLOSED","TRADE_REQUEST_CANCEL","UI_INFO_MESSAGE","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_INTERRUPTED","BAG_UPDATE_DELAYED","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","PLAYER_FLAGS_CHANGED","SPELLS_CHANGED","ADDON_ACTION_BLOCKED","ADDON_ACTION_FORBIDDEN"}) do
 local ok=pcall(E.RegisterEvent,E,e); if not ok then P.Log("Event fehlt: "..e) end
end
E:SetScript("OnEvent",function(_,event,...)
 if event=="PLAYER_LOGIN" then P.Init(); return end
 if not P.db then return end
 local s=P.db.settings
 if event=="PLAYER_LOGOUT" then P.SaveQueue()
 elseif event=="CHAT_MSG_SYSTEM" then local msg=...; if msg==ERR_TRADE_COMPLETE then P.TradeSuccess() else P.InviteError(msg) end
 elseif event=="UI_ERROR_MESSAGE" then local _,msg=...; P.InviteError(msg)
 elseif event=="CHAT_MSG_CHANNEL" or event=="CHAT_MSG_WHISPER" or event=="CHAT_MSG_SAY" or event=="CHAT_MSG_YELL" then
  P.HandleChat(event,...)
 elseif event=="GROUP_ROSTER_UPDATE" or event=="PLAYER_REGEN_ENABLED" or event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_FLAGS_CHANGED" then P.SessionTick(); P.Pump()
 elseif event=="TRADE_REQUEST" then
  local name=...; local q=P.TradeCustomer(P.PlayerKey(name))
  if P.CanWork() and q and not P.practice then
   P.incoming={name=name,at=clock()}; if s.autoOpen and BeginTrade then pcall(BeginTrade) end
  end
 elseif event=="TRADE_SHOW" then P.TradeShow()
 elseif event=="TRADE_ACCEPT_UPDATE" then P.TradeAcceptUpdate(...)
 elseif event=="TRADE_MONEY_CHANGED" or event=="TRADE_PLAYER_ITEM_CHANGED" or event=="TRADE_TARGET_ITEM_CHANGED" then
  if P.trade and not P.trade.closed then P.trade.confirmed=nil end; P.Refresh()
 elseif event=="TRADE_CLOSED" then
  local t=P.trade; if t then t.closed=true; later(2,function() if P.trade==t then P.trade=nil; P.Refresh() end end) end
  P.incoming=nil; P.Refresh()
 elseif event=="TRADE_REQUEST_CANCEL" then P.incoming=nil
 elseif event=="UI_INFO_MESSAGE" then
  local id,msg=...
  if (ERR_TRADE_COMPLETE and msg==ERR_TRADE_COMPLETE) or (LE_GAME_ERR_TRADE_COMPLETE and id==LE_GAME_ERR_TRADE_COMPLETE) then P.TradeSuccess() end
 elseif event=="UNIT_SPELLCAST_SUCCEEDED" then
  local unit,guid,id=...
  if unit=="player" and not blocked(id) then
   if P.cast and id==P.cast.id then
    local cast=P.cast; P.cast=nil
    if cast.kind=="portal" then P.PortalSucceeded(cast,guid) else P.Refresh() end
   elseif not P.cast and P.ObserveManualPortal then P.ObserveManualPortal(id,guid) end
  end
 elseif event=="UNIT_SPELLCAST_FAILED" or event=="UNIT_SPELLCAST_INTERRUPTED" then
  local unit,_,id=...; if unit=="player" and P.cast and id==P.cast.id then P.cast=nil; P.Refresh() end
 elseif event=="BAG_UPDATE_DELAYED" or event=="SPELLS_CHANGED" then P.Refresh()
 elseif event=="ADDON_ACTION_BLOCKED" or event=="ADDON_ACTION_FORBIDDEN" then
  local addon,func=...
  if addon=="OnePullPortal" then
   if tostring(func):find("Invite") then s.autoInvite=false; P.MarkInviteBlocked() end
   if tostring(func):find("BeginTrade") then s.autoOpen=false end
   if tostring(func):find("Container") or tostring(func):find("TradeButton") then s.fillTrade=false end
   P.Log("API blockiert: "..tostring(func)); P.Refresh()
  end
 end
end)
local elapsed=0
E:SetScript("OnUpdate",function(_,dt)
 if not P.db then return end
 elapsed=elapsed+dt; if elapsed>=2 then elapsed=0; P.SessionTick(); P.Pump() end
end)
