local _, P = ...
P.version = "1.0.3-rc4-security"
P.languages = {{"de","Deutsch"},{"en","English"},{"fr","Français"},{"es","Español"},{"it","Italiano"},{"pl","Polski"},{"ru","Русский"},{"pt","Português"}}
P.cities = {
  {id="og",name="Orgrimmar",spell=11417,faction="Horde",aliases="og,org,orgrimmar,orgrimar,ogrimmar,оргриммар,орг"},
  {id="uc",name="Unterstadt",spell=11418,faction="Horde",aliases="uc,under city,undercity,unterstadt,fossoyeuse,entrañas,sepulcra,podmiasto,подгород,подгородье,cidade baixa"},
  {id="tb",name="Donnerfels",spell=11420,faction="Horde",aliases="tb,thunder bluff,thunderbluff,donnerfels,les pitons du tonnerre,pitons du tonnerre,cima del trueno,picco del tuono,gromowładne urwisko,громовой утес,громовой утёс,penhasco do trovão"},
  {id="sw",name="Sturmwind",spell=10059,faction="Alliance",aliases="sw,stormwind,sturmwind,hurlevent,ventormenta,roccavento,wicher,штормград,ventobravo"},
  {id="if",name="Eisenschmiede",spell=11416,faction="Alliance",aliases="if,ironforge,eisenschmiede,forgefer,forjaz,forgiardente,żelazna kuźnia,стальгорн,altaforja"},
  {id="darn",name="Darnassus",spell=11419,faction="Alliance",aliases="darn,darnassus,darnaso,darnassos,дарнас,дарнасс"}
}
P.byCity = {}
for _,c in ipairs(P.cities) do P.byCity[c.id]=c end
P.products = {
 water={{5504,5350},{5505,2288},{5506,2136},{6127,3772},{10138,8077},{10139,8078},{10140,8079}},
 food={{587,5349},{597,1113},{990,1114},{6129,1487},{10144,8075},{10145,8076},{28612,22895}}
}
P.itemKinds = {}
for kind,ranks in pairs(P.products) do for _,r in ipairs(ranks) do P.itemKinds[r[2]]=kind end end
P.words = {
 de={portal="portal,port,portale,teleport,porten",water="wasser,magierwasser,trinkwasser",food="brot,essen,magierbrot",request="suche,brauche,kaufe,bitte,kann,jemand,wer,benötige",seller="verkaufe,biete,portalservice,verkauf,ich mache portale"},
 en={portal="portal,port,portals,tp,teleport",water="water,mage water,drink",food="food,bread,mage food",request="wtb,lf,looking for,need,buy,please,pls,anyone,can someone",seller="wts,selling,sell,offering,portal service,lf customers"},
 fr={portal="portail,portails,tp,teleportation,téléportation",water="eau,boisson",food="pain,nourriture",request="cherche,besoin,achete,achète,svp,quelqu un",seller="vends,vente,propose"},
 es={portal="portal,tp,teletransporte",water="agua,bebida",food="pan,comida",request="busco,necesito,compro,por favor,alguien",seller="vendo,venta,ofrezco"},
 it={portal="portale,portal,tp,teletrasporto",water="acqua",food="pane,cibo",request="cerco,compro,serve,per favore,qualcuno",seller="vendo,vendita,offro"},
 pl={portal="portal,port,tp,teleport",water="woda,wode,wodę",food="chleb,jedzenie",request="szukam,kupie,kupię,potrzebuje,potrzebuję,prosze,proszę",seller="sprzedam,sprzedaje,sprzedaję,oferuje"},
 ru={portal="портал,порт,тп,телепорт",water="вода,воду,воды",food="хлеб,еда,еду",request="куплю,ищу,нужен,нужна,нужно,пожалуйста,кто",seller="продам,продаю,продажа"},
 pt={portal="portal,tp,teleporte",water="água,agua,bebida",food="pão,pao,comida",request="procuro,preciso,compro,por favor,alguem,alguém",seller="vendo,venda,ofereço,ofereco"}
}
P.localized={
 de={og="Orgrimmar",uc="Unterstadt",tb="Donnerfels",sw="Sturmwind",["if"]="Eisenschmiede",darn="Darnassus",water="Wasser",food="Brot",tip="Freiwilliges Trinkgeld"},
 en={og="Orgrimmar",uc="Undercity",tb="Thunder Bluff",sw="Stormwind",["if"]="Ironforge",darn="Darnassus",water="water",food="food",tip="Optional tip"},
 fr={og="Orgrimmar",uc="Fossoyeuse",tb="Pitons du Tonnerre",sw="Hurlevent",["if"]="Forgefer",darn="Darnassus",water="eau",food="pain",tip="Pourboire libre"},
 es={og="Orgrimmar",uc="Entrañas",tb="Cima del Trueno",sw="Ventormenta",["if"]="Forjaz",darn="Darnassus",water="agua",food="pan",tip="Propina voluntaria"},
 it={og="Orgrimmar",uc="Sepulcra",tb="Picco del Tuono",sw="Roccavento",["if"]="Forgiardente",darn="Darnassus",water="acqua",food="pane",tip="Mancia facoltativa"},
 pl={og="Orgrimmar",uc="Podmiasto",tb="Thunder Bluff",sw="Stormwind",["if"]="Ironforge",darn="Darnassus",water="woda",food="chleb",tip="Dobrowolny napiwek"},
 ru={og="Оргриммар",uc="Подгород",tb="Громовой Утёс",sw="Штормград",["if"]="Стальгорн",darn="Дарнас",water="вода",food="хлеб",tip="Чаевые по желанию"},
 pt={og="Orgrimmar",uc="Cidade Baixa",tb="Penhasco do Trovão",sw="Ventobravo",["if"]="Altaforja",darn="Darnassus",water="água",food="pão",tip="Gorjeta opcional"}
}
P.messageKeys={"invite","price","paid","portal","supplies","wait","askCity","tooFar","cancel","where"}
P.messageLabels={invite="Bei Einladung",price="Preis / Trinkgeld",paid="Nach Zahlung",portal="Nach Portal",supplies="Nach Wasser / Brot",wait="Warteschlange",askCity="Zielstadt erfragen",tooFar="Treffpunkt",cancel="Anfrage storniert",where="Standort erfragen"}
-- Every outgoing template is optional and editable; disabled by default except invite.
P.defaultMessages={
 de={"Hi {name}! Deine Bestellung: {order}.","Preis: {price}.","Danke für {amount}!","Portal steht. Gute Reise!","Danke, viel Spaß!","Einen Moment bitte."},
 en={"Hi {name}! Your order: {order}.","Price: {price}.","Thanks for {amount}!","Portal is ready. Safe travels!","Thanks, enjoy!","One moment please."},
 fr={"Salut {name} ! Commande : {order}.","Prix : {price}.","Merci pour {amount} !","Portail prêt !","Merci !","Un instant, svp."},
 es={"Hola {name}! Pedido: {order}.","Precio: {price}.","Gracias por {amount}!","Portal listo!","Gracias!","Un momento, por favor."},
 it={"Ciao {name}! Ordine: {order}.","Prezzo: {price}.","Grazie per {amount}!","Portale pronto!","Grazie!","Un momento, per favore."},
 pl={"Cześć {name}! Zamówienie: {order}.","Cena: {price}.","Dzięki za {amount}!","Portal gotowy!","Dzięki!","Chwileczkę."},
 ru={"Привет, {name}! Заказ: {order}.","Цена: {price}.","Спасибо за {amount}!","Портал готов!","Спасибо!","Минуточку."},
 pt={"Olá {name}! Pedido: {order}.","Preço: {price}.","Obrigado por {amount}!","Portal pronto!","Obrigado!","Um momento, por favor."}
}
local extraMessages={
 de={"Wohin möchtest du?","Ich stehe in {location}.","Okay, Auftrag storniert.","In welcher Stadt bist du?"},
 en={"Which city do you need?","I'm in {location}.","Okay, order canceled.","Which city are you in?"},
 fr={"Quelle ville ?","Je suis à {location}.","Commande annulée.","Tu es dans quelle ville ?"},
 es={"¿A qué ciudad?","Estoy en {location}.","Pedido cancelado.","¿En qué ciudad estás?"},
 it={"Quale città?","Sono a {location}.","Ordine annullato.","In quale città sei?"},
 pl={"Do którego miasta?","Jestem w {location}.","Zamówienie anulowane.","W jakim mieście jesteś?"},
 ru={"В какой город?","Я в {location}.","Заказ отменён.","В каком ты городе?"},
 pt={"Para qual cidade?","Estou em {location}.","Pedido cancelado.","Em qual cidade estás?"}
}
for lang,arr in pairs(extraMessages) do for _,v in ipairs(arr) do table.insert(P.defaultMessages[lang],v) end end
function P.Defaults()
 local d={schema=2,identityVersion=0,settings={smartGroups=true,preferRegular=false,loyaltyDiscount=false,loyaltyOrders=3,loyaltyPercent=10,stockRunes=5,runeCost=0,advertProfile=1,autoRestore=true,smartScanner=true,sortPaid=true,markRegular=true,communityBlock=false,languages={de=true,en=true},services={portal=true,water=true,food=true},channels={trade=true,general=false,whisper=true,say=false,yell=false},ignore="lfm,boost,enchant,verzauberung,water walking,wasserwandeln",extra={portal="",water="",food="",request=""},aliases={},autoInvite=true,whisperOnInvite=false,autoOpen=true,batchMax=4,inviteSpacing=0.6,waitPendingBeforePortal=true,allowUnknownPickup=true,expireSeconds=180,fillTrade=true,cleanup=true,portalSeconds=60,autoStock=false,stockWater=40,stockFood=20,advertOnKey=false,advertText="Mage in {location}: Portale {portals}, Wasser und Brot. /w me!",advertChannel=2,advertInterval=180,reagentMode="auto",allowFriendsFree=true,reagentWarning=true,key="F8",bind=false,priceMode="minimum",prices={og=50,uc=50,tb=50,sw=50,["if"]=50,darn=50,water=0,food=0},defaultQty=20,minQty=1,sound=true,pauseAFK=true,scale=0.9,alpha=1,mini=false,templates={},notify={invite=true,price=false,paid=false,portal=false,supplies=false,wait=false,askCity=true,tooFar=false,cancel=false,where=false}},blacklist={},friends={},customers={},ratings={},history={},resume={},safety={},lastAdverts={},totals={copper=0,portals=0,water=0,food=0,trades=0},days={}}
 for _,c in ipairs(P.cities) do d.settings.aliases[c.id]=c.aliases end
 for lang,arr in pairs(P.defaultMessages) do d.settings.templates[lang]={}; for i,k in ipairs(P.messageKeys) do d.settings.templates[lang][k]=arr[i] end end
 return d
end
function P.Fill(t,d)
 if type(t)~="table" then t={} end
 for k,v in pairs(d) do
  if type(v)=="table" then t[k]=P.Fill(t[k],v)
  elseif type(t[k])~=type(v) then t[k]=v end
 end
 return t
end
function P.Money(c)
 c=math.max(0,math.floor(tonumber(c) or 0))
 local g,s,b=math.floor(c/10000),math.floor(c/100)%100,c%100
 return ((g>0 and g.."g " or "")..(s>0 and s.."s " or "")..((b>0 or c==0) and b.."c" or "")):gsub("%s+$","")
end
function P.CityName(id)
 local c=P.byCity[id]; if not c then return "—" end
 if C_Spell and C_Spell.GetSpellName then
  local s=C_Spell.GetSpellName(c.spell)
  if type(s)=="string" then return s:gsub("^[^:]+:%s*","") end
 end
 return c.name
end
