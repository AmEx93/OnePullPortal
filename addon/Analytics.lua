local _, P = ...
-- Durable aggregates, separate from the existing 500-row history. Starts
-- with the first 0.5 booking; existing totals and customer history are kept.
local function add(t,k,v) if v>0 then t[k]=(t[k] or 0)+v end end
function P.Analytics()
 local d=P.db
 if type(d.analytics)~="table" then d.analytics={since=time(),daily={},destinations={},cityGold={},hourGold={},weekdayGold={}} end
 return d.analytics
end
function P.Business()
 local a=P.Analytics()
 if type(a.business)~="table" then
  a.business={since=time(),gross=0,tips=0,casts=0,shared=0,orders=0,manual=0,portalRevenue=0,estimatedCosts=0,pricedCasts=0,hourGold={},hourSeconds={},cities={},modes={}}
 end
 return a.business
end
local function modeRow(b,mode)
 b.modes[mode]=b.modes[mode] or {orders=0,gross=0,tips=0}; return b.modes[mode]
end
local function cityRow(b,city)
 local k=city or "supplies"; b.cities[k]=b.cities[k] or {gold=0,casts=0,orders=0,tips=0}; return b.cities[k]
end
function P.AnalyticsWork(seconds,at)
 if seconds<=0 then return end
 -- Only measured active intervals; do not infer hours from downtime.
 seconds=math.min(seconds,300)
 local b=P.Business()
 local cursor=at
 while seconds>0 do
  local h=date("%H",cursor-1); local elapsed=tonumber(date("%M",cursor-1))*60+tonumber(date("%S",cursor-1))+1
  local part=math.min(seconds,elapsed)
  add(b.hourSeconds,h,part); seconds=seconds-part; cursor=cursor-part
 end
end
function P.AnalyticsFinish(q,at)
 if q.businessTracked then return end
 local b=P.Business(); b.orders=b.orders+1
 if q.manualCompleted then b.manual=b.manual+1 end
 -- Cohort compares completed orders, not separate payments. Manual
 -- confirmations remain labelled; no invented gold.
 local mode=(q.quoteMode or P.db.settings.priceMode)=="tip" and "tip" or P.Price(q)>0 and "minimum" or "free"
 local row=modeRow(b,mode); row.orders=row.orders+1
 local paid=math.max(0,q.paid or 0)
 row.gross=row.gross+paid; row.tips=row.tips+math.max(0,paid-P.Price(q))
 local city=cityRow(b,q.city); city.orders=city.orders+1
 if q.city then b.portalRevenue=b.portalRevenue+paid end
 q.businessTracked=mode; q.businessPortal=not not q.city
end
function P.BusinessRates()
 local b=P.Business(); local rows={}
 for h,seconds in pairs(b.hourSeconds) do
  if seconds>=300 then rows[#rows+1]={hour=h,seconds=seconds,rate=(b.hourGold[h] or 0)*3600/seconds} end
 end
 table.sort(rows,function(x,y)if x.rate~=y.rate then return x.rate>y.rate end return x.hour<y.hour end)
 return rows
end
function P.AnalyticsPortal(city,at)
 local a=P.Analytics()
 add(a.daily,date("!%Y-%m-%d",at or time()),1)
 if city and P.byCity[city] then add(a.destinations,city,1) end
 local b=P.Business(); b.casts=b.casts+1
 local c=cityRow(b,city); c.casts=c.casts+1
 local cost=P.db.settings.reagentMode=="free" and 0 or math.max(0,math.floor((P.db.settings.runeCost or 0)*100+.5))
 if P.db.settings.reagentMode=="free" or cost>0 then b.pricedCasts=b.pricedCasts+1; b.estimatedCosts=b.estimatedCosts+cost end
end
function P.AnalyticsRecord(q,kind,copper,at)
 local a=P.Analytics()
 if kind=="portal" or kind=="portal_manual" then P.AnalyticsPortal(q.city,at)
 elseif kind=="portal_share" or kind=="portal_share_manual" then local b=P.Business(); b.shared=b.shared+1 end
 if kind~="trade" or copper<=0 then return end
 add(a.cityGold,q.city or "supplies",copper)
 add(a.hourGold,date("%H",at),copper)
 add(a.weekdayGold,date("%w",at),copper)
 local price=P.Price(q); local paid=q.paid or 0
 local tip=math.max(0,paid-price)-math.max(0,paid-copper-price)
 local b=P.Business(); b.gross=b.gross+copper; b.tips=b.tips+math.max(0,tip)
 add(b.hourGold,date("%H",at),copper)
 local city=cityRow(b,q.city); city.gold=city.gold+copper; city.tips=city.tips+math.max(0,tip)
 if q.businessTracked then
  local row=modeRow(b,q.businessTracked); row.gross=row.gross+copper; row.tips=row.tips+math.max(0,tip)
  if q.businessPortal then b.portalRevenue=b.portalRevenue+copper end
 end
 local customer=P.db.customers[q.key]
 if customer then customer.tips=(customer.tips or 0)+math.max(0,tip) end
end
function P.CommunityMetrics()
 local a=P.Analytics(); local days={}; local dates={}
 for day,n in pairs(a.daily) do dates[#dates+1]=day end
 table.sort(dates,function(x,y)return x>y end)
 local cutoff=date("!%Y-%m-%d",time()-30*86400)
 for i=1,math.min(31,#dates) do local day=dates[i]; if day>=cutoff then days[day]=a.daily[day] end end
 for day in pairs(a.daily) do if day<cutoff then a.daily[day]=nil end end
 return days,a.destinations
end
