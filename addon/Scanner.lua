local _, P = ...
local upper="ÄÖÜÀÁÂÃÉÈÊËÍÌÎÓÒÔÕÚÙÛÇÑŁĄĆĘŃŚŹŻАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
local lower="äöüàáâãéèêëíìîóòôõúùûçñłąćęńśźżабвгдеёжзийклмнопрстуфхцчшщъыьэюя"
local function chars(s) local a={} for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do a[#a+1]=c end return a end
local map={} local a,b=chars(upper),chars(lower); for i,v in ipairs(a) do map[v]=b[i] end
function P.Normalize(s)
 s=tostring(s or ""):gsub("|H[^|]*|h(.-)|h","%1"):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t"," "):gsub("|A.-|a"," "):lower()
 s=s:gsub("[\194-\244][\128-\191]*",function(c)return map[c] or c end)
 s=s:gsub("–"," "):gsub("—"," "):gsub("’"," "):gsub(" "," ")
 s=s:gsub("[%-_/.,:;!?%(%)[%]{}'\"]"," "):gsub("%s+"," ")
 return " "..s:match("^%s*(.-)%s*$").." "
end
function P.Has(s,list)
 for w in tostring(list or ""):gmatch("[^,;\n]+") do
  local term=P.Normalize(w); if term~="  " and s:find(term,1,true) then return true,w end
 end
 return false
end
local allSellers="wts,offering,verkaufe,biete,portalservice,portal service,vends,vendo,sprzedam,продам,продаю,lf customers"
local buyerSellerQueries="anyone selling,anyone sell,anybody selling,anybody sell,who sells,who is selling,can someone sell,does anyone sell,do you sell,any mage selling"
local clearOffers="portals available,available portals,portal available,portal prices,portals for sale,portals here,portale verfügbar,portale ab sofort,portale gegen gold,portale im angebot,portails disponibles,portales disponibles"
local completed="already got a portal,already got port,already got one,found a portal,found one,portal found,got a portal,got one thanks,no longer need a portal,no portal needed,don t need a portal,thanks for the portal,thanks for port,thx for port,kein portal mehr,hab schon ein portal,habe schon ein portal,portal gefunden,portal bekommen,danke fürs portal,danke für das portal,plus besoin de portail,j ai trouvé un portail,gracias por el portal,ya tengo portal"
local noWater="no water,no mage water,without water,kein wasser,keine wasser,ohne wasser,sans eau,sin agua,bez wody"
local noFood="no food,no bread,without food,without bread,kein brot,kein essen,ohne brot,ohne essen,sans pain,sin pan,bez chleba"
function P.IsCancellation(raw)
 local s=P.Normalize(raw)
 local short={cancel=true,stop=true,storno=true,abbestellen=true,["doch nicht"]=true,["nein danke"]=true,["no thanks"]=true}
 if short[s:match("^%s*(.-)%s*$")] then return true end
 return P.Has(s,"cancel my order,cancel the portal,please cancel,bitte stornieren,kein portal mehr,no longer need a portal,no portal needed,doch kein portal")
end
local stackTerms={"stack","stacks","stapel","pile","piles","montón","montones","stacks de","stos","stosy","стак","стака","стаков"}
local function qtyNear(s,terms,min)
 local tokens,seen={},{}
 for w in tostring(terms or ""):gmatch("[^,;\n]+") do
  local t=P.Normalize(w):match("^%s*(.-)%s*$")
  if t~="" and not seen[t] and s:find(" "..t.." ",1,true) then tokens[#tokens+1]=t; seen[t]=true end
 end
 table.sort(tokens,function(a,b)return #a>#b end)
 local function quantity(n,mul)
  if not n then return nil end
  n=tonumber(n); if not n or n<=0 then return 0 end
  return math.max(min,math.min(120,n*(mul or 1)))
 end
 local function escaped(w)return (w:gsub("([^%w])","%%%1")) end
 for _,raw in ipairs(tokens) do
  local p=escaped(raw)
  for _,stack in ipairs(stackTerms) do
   local st=escaped(stack)
   local n=s:match(" (%d+) *x? *"..st.." "..p.." ") or s:match(" (%d+) *x? *"..st.." of "..p.." ") or s:match(" (%d+) *x? *"..st.." de "..p.." ") or s:match(" "..p.." (%d+) *x? *"..st.." ")
   if n then return quantity(n,20) end
  end
  local n,a=s:match(" (%d+) *x *(%d+) "..p.." ")
  if not n then n,a=s:match(" "..p.." (%d+) *x *(%d+) ") end
  if n then return quantity(n,tonumber(a)) end
 end
 for _,raw in ipairs(tokens) do
  local p=escaped(raw)
  for at,n in s:gmatch(" ()(%d+) *x? +"..p.." ") do
   local left=s:sub(1,at-1)
   if not left:match(" level $") and not left:match(" lvl $") and not left:match(" stufe $") then return quantity(n) end
  end
  local n,after=s:match(" "..p.." +x? *(%d+) ()")
  if n then
   local nextWord=s:sub(after):match("^(%S+)")
   if not nextWord or not ({g=true,s=true,c=true,gold=true,silver=true,copper=true,silber=true,kupfer=true})[nextWord] then return quantity(n) end
  end
 end
 return nil
end
function P.Scan(raw,settings,whisper)
 local s=P.Normalize(raw)
 if P.Has(s,settings.ignore) then return nil,"Ignorierliste" end
 local buyerSeller=P.Has(s,buyerSellerQueries)
 if P.Has(s,allSellers) or (P.Has(s,"sell,selling") and not buyerSeller) then return nil,"Verkaufsangebot" end
 if settings.smartScanner~=false then
  if P.Has(s,clearOffers) then return nil,"Verkaufsangebot" end
  if P.Has(s,completed) then return nil,"Anfrage bereits erledigt" end
 end
 local hit={portal=false,water=false,food=false,request=false}; local language="en"; local best=-1
 local terms={water=settings.extra.water or "",food=settings.extra.food or ""}
 if buyerSeller then hit.request=true end
 for _,entry in ipairs(P.languages) do
  local l=entry[1]; local dict=P.words[l]
  if settings.languages[l] and P.Has(s,dict.seller) and not (l=="en" and buyerSeller) then return nil,"Verkaufsangebot ("..l..")" end
  if settings.languages[l] then
   local score=0
   for _,k in ipairs({"portal","water","food","request"}) do
    if P.Has(s,dict[k]) then hit[k]=true; score=score+(k=="request" and 3 or 1) end
   end
   if score>best then best=score; language=l end
   terms.water=terms.water..","..dict.water; terms.food=terms.food..","..dict.food
  end
 end
 for k,_ in pairs(hit) do if P.Has(s,settings.extra[k]) then hit[k]=true end end
 if best<0 then return nil,"Keine Sprache aktiviert" end
 if not hit.portal and not hit.water and not hit.food then return nil,"Keine eindeutige Anfrage" end
 local city,pickup,count=P.Route(s,settings,raw)
 -- Portal+city is enough even without LF; city alone never triggers, including whispers.
 local order={lang=language,pickup=pickup,city=settings.services.portal and hit.portal and city or nil,water=0,food=0,mentionedWater=hit.water,mentionedFood=hit.food}
 if settings.smartScanner~=false then
  if P.Has(s,noWater..",water elemental,water totem,water breathing,water quest,quest water,elemental water,essence of water,pure water,holy water,water essence,wasserelementar,essenz des wassers,elementarwasser,heiliges wasser,water breathing potion") then hit.water=false end
  if P.Has(s,noFood..",bread recipe,food buff recipe,food quest,food buff,buff food,futter,pet food,food for pet") then hit.food=false end
 end
 local function amount(kind)
  if not settings.services[kind] or not hit[kind] then return 0 end
  local quantity=qtyNear(s,terms[kind],settings.minQty)
  if quantity~=nil then return quantity end
  if hit.request or whisper or order.city or (hit.portal and settings.services.portal) then return math.max(settings.minQty,math.min(120,settings.defaultQty)) end
  return 0
 end
 order.water=amount("water"); order.food=amount("food")
 if settings.services.portal and hit.portal and not city then
  return nil,count>1 and "Mehrdeutige Zielstadt" or "Zielstadt fehlt",language,order
 end
 if not order.city and order.water==0 and order.food==0 then return nil,hit.portal and "Zielstadt fehlt" or "Keine eindeutige Anfrage" end
 return order,"Erkannt"
end

-- Route parsing: two cities are accepted only if an explicit direction
-- distinguishes origin from destination. City names alone never auto-invite.
function P.Route(s,settings,raw)
 local text=P.Normalize((raw or ""):gsub("%-%s*>"," nach "):gsub("→"," nach "))
 local hits={}
 for _,c in ipairs(P.cities) do
  local first
  for term in tostring(settings.aliases[c.id] or ""):gmatch("[^,;\n]+") do
   local normalized=P.Normalize(term)
   local at=normalized~="  " and text:find(normalized,1,true) or nil
   -- The Ironforge abbreviation "if" is also a common English conjunction.
   -- Keep explicit uppercase IF and direct destination wording, but never
   -- interpret "port OG if possible" as a two-city itinerary.
   if at and c.id=="if" and normalized==" if " then
    local left=text:sub(1,at)
    local right=text:sub(at+#normalized)
    local explicit=(raw or ""):find("%f[%a]IF%f[%A]") or left:match(" to $") or left:match(" from $") or left:match(" nach $") or left:match(" von $")
    local conditional=right:match("^possible ") or right:match("^you ") or right:match("^someone ") or right:match("^anyone ") or right:match("^available ") or right:match("^needed ") or right:match("^u ")
    local directional=left:match(" to $") or left:match(" from $") or left:match(" nach $") or left:match(" von $")
    if (conditional and not directional) or (not explicit and not (right=="" and (left:match(" port $") or left:match(" portal $") or left:match(" tp $")))) then at=nil end
   end
   if at and (not first or at<first) then first=at end
  end
  if first then hits[#hits+1]={id=c.id,at=first} end
 end
 table.sort(hits,function(a,b)return a.at<b.at end)
 if #hits==0 then return nil,nil,0 end
 if #hits>2 then return nil,nil,#hits end
 local from={"from","aus","von","depuis","desde","da","из","z"}
 local to={"to","nach","vers","hacia","para","do","в"}
 local function markerBefore(city,markers)
  local left=text:sub(1,city.at)
  for _,m in ipairs(markers) do
   if left:sub(-#m-2)==" "..m.." " then return true end
  end
  return false
 end
 if #hits==1 then
  if markerBefore(hits[1],from) then return nil,hits[1].id,1 end
  return hits[1].id,nil,1
 end
 local a,b=hits[1],hits[2]
 local fa,fb=markerBefore(a,from),markerBefore(b,from)
 local ta,tb=markerBefore(a,to),markerBefore(b,to)
 if (fa and fb) or (ta and tb) then return nil,nil,2 end
 if fa or tb then if fb or ta then return nil,nil,2 end return b.id,a.id,2 end
 if fb or ta then return a.id,b.id,2 end
 return nil,nil,2
end
