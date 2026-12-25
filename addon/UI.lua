local _, P = ...
local U={}
-- Original, compact slate interface with gold service metrics and teal actions.
local gold={.98,.78,.43}; local purple={.70,.63,1}; local muted={.61,.67,.75}; local green={.38,.88,.72}
local ink={.92,.95,.99}; local red={1,.42,.46}; local border={.155,.19,.25}
local surface={.075,.095,.132}; local base={.043,.056,.082}
local white="Interface\\Buttons\\WHITE8X8"
local function color(fs,c) fs:SetTextColor(c[1],c[2],c[3]) end
local function skin(f,r,g,b,a)
 f:SetBackdrop({bgFile=white,edgeFile=white,edgeSize=1})
 f:SetBackdropColor(r or surface[1],g or surface[2],b or surface[3],a or 1)
 f:SetBackdropBorderColor(border[1],border[2],border[3],1)
end
local function panel(parent,r,g,b,a)
 local f=CreateFrame("Frame",nil,parent,"BackdropTemplate"); skin(f,r,g,b,a); return f
end
local function label(parent,text,size,clr)
 local f=parent:CreateFontString(nil,"OVERLAY")
 f:SetFont(STANDARD_TEXT_FONT,size or 12,""); f:SetText(text or ""); f:SetJustifyH("LEFT"); color(f,clr or ink); return f
end
local function place(obj,parent,x,y,w,h)
 obj:ClearAllPoints(); obj:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y); if w then obj:SetWidth(w) end; if h then obj:SetHeight(h) end; return obj
end
local function buttonTone(b,tone)
 local bg,fg={.115,.145,.2},ink
 if tone=="primary" then bg={.09,.32,.28}; fg=green
 elseif tone=="advert" then bg={.25,.19,.09}; fg=gold
 elseif tone=="danger" then bg={.28,.105,.14}; fg=red
 elseif tone=="selected" then bg={.12,.24,.31}; fg=green
 elseif tone=="quiet" then bg={.073,.092,.13}; fg=muted end
 b:SetBackdropColor(bg[1],bg[2],bg[3],1); b:SetBackdropBorderColor(border[1],border[2],border[3],1); color(b.caption,fg)
end
local function btn(parent,text,w,h,fn,tone)
 local b=CreateFrame("Button",nil,parent,"BackdropTemplate"); skin(b)
 b:SetSize(w or 90,h or 25)
 b.caption=label(b,text,12); b.caption:SetPoint("CENTER"); b.caption:SetJustifyH("CENTER")
 b:SetFontString(b.caption); b:SetText(text); buttonTone(b,tone)
 b:SetHighlightTexture(white); b:GetHighlightTexture():SetVertexColor(.65,.8,1,.10)
 b:SetPushedTexture(white); b:GetPushedTexture():SetVertexColor(0,0,0,.22)
 b:SetScript("OnClick",fn); return b
end
local function field(parent,max)
 local e=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
 skin(e,.038,.049,.073,1); e:SetFont(STANDARD_TEXT_FONT,12,""); e:SetTextColor(ink[1],ink[2],ink[3])
 e:SetTextInsets(10,10,0,0); e:SetAutoFocus(false); e:SetMaxLetters(max or 255)
 return e
end
local function stripe(parent,x,y,w,h,c)
 local f=panel(parent,c[1],c[2],c[3],1); f:SetBackdropBorderColor(c[1],c[2],c[3],1); return place(f,parent,x,y,w,h)
end
local function safe() if InCombatLockdown() then P.Print("Erst nach dem Kampf."); return false end return true end
local function showFrame(f,show) if safe() then if show then f:Show() else f:Hide() end end end
local function draggable(f)
 f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
 f:SetScript("OnDragStart",function(self) if safe() then self:StartMoving() end end)
 f:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
end
local function actionSkin(b)
 b:SetNormalTexture(white); b:GetNormalTexture():SetVertexColor(.095,.33,.29)
 b:SetHighlightTexture(white); b:GetHighlightTexture():SetVertexColor(.42,.95,.78,.16)
 b:SetPushedTexture(white); b:GetPushedTexture():SetVertexColor(.045,.17,.15)
end
function P.UpdateBinding()
 if not U.main or InCombatLockdown() then return end
 ClearOverrideBindings(U.main)
 local s=P.db.settings
 if s.bind and P.active and U.main:IsShown() then
  local key=s.key:upper()
  if key:match("^[%w%-]+$") and #key<25 then
   local ok=pcall(SetOverrideBindingClick,U.main,false,key,"OnePullPortalActionButton","LeftButton")
   if not ok then P.Print("Tastenkürzel ungültig.") end
  end
 end
end
local function setMini()
 if not safe() then return end
 local m=P.db.settings.mini
 U.main:SetSize(m and 350 or 760,m and 148 or 448)
 U.body:SetShown(not m); U.stats:SetShown(not m)
 U.miniKey:SetShown(m); U.badge:SetShown(not m)
 U.action:ClearAllPoints()
 U.action:SetPoint("BOTTOMLEFT",U.main,"BOTTOMLEFT",14,m and 13 or 39)
 U.action:SetSize(m and 322 or 558,44)
 U.advert:ClearAllPoints()
 if m then
  U.advert:SetPoint("TOPRIGHT",U.main,"TOPRIGHT",-14,-54); U.advert:SetSize(112,32)
  U.miniKey:SetWidth(198)
 else
  U.advert:SetPoint("BOTTOMRIGHT",U.main,"BOTTOMRIGHT",-14,39); U.advert:SetSize(164,44)
  U.miniKey:SetWidth(322)
 end
 U.status:SetShown(not m); U.version:SetShown(not m); U.syncBadge:SetShown(not m)
 U.top:SetWidth(m and 115 or 225); U.top:SetText(m and "One Pull" or "One Pull Portal")
 P.Refresh()
end
local function makeScroll(parent,x,y,w,h)
 local s=CreateFrame("ScrollFrame",nil,parent,"UIPanelScrollFrameTemplate")
 place(s,parent,x,y,w,h)
 local body=CreateFrame("Frame",nil,s); body:SetSize(w-22,h); s:SetScrollChild(body)
 return s,body
end
-- Reuse settings rows when switching pages; WoW frames cannot be destroyed.
local function listClear(body)
 if body.widgets then for _,w in ipairs(body.widgets) do if w.input then w.input:ClearFocus() end; w:Hide() end end
 body.widgets={}; body.y=8; body.used={}; body.pool=body.pool or {}
end
local function borrow(body,key,make)
 local i=(body.used[key] or 0)+1; body.used[key]=i
 body.pool[key]=body.pool[key] or {}
 local w=body.pool[key][i]
 if not w then w=make(); body.pool[key][i]=w end
 w:Show(); body.widgets[#body.widgets+1]=w; return w
end
local function section(body,s)
 local f=borrow(body,"section",function()
  local row=panel(body,.083,.109,.151,1); stripe(row,0,0,3,28,green); row.text=place(label(row,"",13,green),row,12,5); return row
 end)
 f.text:SetText(s); place(f,body,0,body.y,body:GetWidth(),28); body.y=body.y+34
end
local function note(body,s)
 local f=borrow(body,"note",function() local w=label(body,"",11,muted); w:SetWordWrap(true); return w end)
 f:SetText(s); place(f,body,10,body.y,body:GetWidth()-20,38); body.y=body.y+42
end
local function check(body,s,value,fn)
 local w=borrow(body,"check",function()
  local row=panel(body,.062,.081,.114,1)
  row.text=label(row,"",12); row.text:SetWordWrap(true); row.text:SetMaxLines(2)
  row.toggle=btn(row,"",60,24,nil,"quiet"); return row
 end)
 place(w,body,0,body.y,body:GetWidth(),36)
 w.text:SetText(s); place(w.text,w,10,3,body:GetWidth()-93,30)
 place(w.toggle,w,body:GetWidth()-70,6,60,24)
 local v=not not value
 local function draw() w.toggle:SetText(v and "AN" or "AUS"); buttonTone(w.toggle,v and "primary" or "quiet") end
 draw()
 w.toggle:SetScript("OnClick",function()if not safe() then return end; v=not v; fn(v); draw(); P.Refresh() end)
 body.y=body.y+40
end
local function edit(body,title,value,fn,max)
 local w=borrow(body,"edit",function()
  local row=panel(body,.062,.081,.114,1)
  row.title=label(row,"",12,muted); row.title:SetWordWrap(true); row.title:SetMaxLines(2)
  row.input=field(row,max); row.save=btn(row,"Speichern",82,28,nil,"selected"); return row
 end)
 local e=w.input
 e:ClearFocus(); e:SetMaxLetters(max or 255); e:SetText(tostring(value or "")); w.title:SetText(title)
 place(w,body,0,body.y,body:GetWidth(),64)
 place(w.title,w,10,5,body:GetWidth()-20,23)
 place(e,w,10,30,body:GetWidth()-112,28)
 place(w.save,w,body:GetWidth()-92,30,82,28)
 w.save:SetText("Speichern")
 local function save() if safe() then fn(e:GetText()); e:ClearFocus(); P.Refresh() end end
 e:SetScript("OnEnterPressed",save); e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
 w.save:SetScript("OnClick",save); body.y=body.y+69; return e
end
local function numeric(body,title,value,fn,min,max)
 return edit(body,title,value,function(s)
  local n=tonumber((s:gsub(",","."))); if n and n>=min and n<=max then fn(n) else P.Print("Ungültiger Wert ("..min.."–"..max..").") end
 end,15)
end
local function textRow(body,s,button,fn)
 local row=borrow(body,"textRow",function()
  local w=panel(body,.062,.081,.114,1); w.text=label(w,"",12); w.text:SetWordWrap(true); w.button=btn(w,"",106,25,nil); return w
 end)
 place(row,body,0,body.y,body:GetWidth(),46); row.text:SetText(s)
 place(row.text,row,10,5,body:GetWidth()-(button and 130 or 20),36)
 if button then row.button:Show(); row.button:SetText(button); place(row.button,row,body:GetWidth()-116,10); row.button:SetScript("OnClick",fn) else row.button:Hide() end
 body.y=body.y+50
end
local function messageRow(body,lang,id)
 local s=P.db.settings
 local w=borrow(body,"message",function()
  local row=panel(body,.062,.081,.114,1); row.title=label(row,"",12,ink)
  row.toggle=btn(row,"",60,23,nil); row.input=field(row,255); row.save=btn(row,"Speichern",82,28,nil,"selected")
  return row
 end)
 place(w,body,0,body.y,body:GetWidth(),69); w.title:SetText(P.messageLabels[id])
 place(w.title,w,10,7,body:GetWidth()-90,21)
 place(w.toggle,w,body:GetWidth()-70,5)
 place(w.input,w,10,34,body:GetWidth()-112,28)
 place(w.save,w,body:GetWidth()-92,34,82,28)
 w.input:SetText(s.templates[lang][id])
 local function draw()
  w.toggle:SetText(s.notify[id] and "AN" or "AUS"); buttonTone(w.toggle,s.notify[id] and "primary" or "quiet")
 end
 draw()
 w.toggle:SetScript("OnClick",function()if safe() then s.notify[id]=not s.notify[id]; draw(); P.Refresh() end end)
 local function save()if safe() then s.templates[lang][id]=w.input:GetText(); w.input:ClearFocus(); P.Refresh() end end
 w.input:SetScript("OnEnterPressed",save); w.input:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
 w.save:SetScript("OnClick",save); body.y=body.y+74
end
local pageTitle={Scanner="Scanner",Suchbegriffe="Suchbegriffe & Ziele",Sprachen="Sprachen",Nachrichten="Chatnachrichten",Service="Dienst & Handel",Einladungen="Einladungen",Preise="Preise & Mengen",Vorrat="Vorrat & Werbung",Anzeige="Anzeige & Tasten",Blacklist="Blacklist & Freunde",Historie="Kunden & Statistik",Debug="Diagnose"}
local pageDescription={Scanner="Kanäle auswählen und die Erkennung testen.",Suchbegriffe="Ausschlüsse, eigene Wörter und Städte verwalten.",Sprachen="Sprachen für die automatische Chat-Erkennung.",Nachrichten="Nachrichten pro Ereignis und Sprache anpassen.",Service="Angebot, Handel und automatische Unterstützung.",Einladungen="Gruppenplätze, Tempo und Wartezeiten.",Preise="Trinkgeld, Mindestpreise und Warenmengen.",Vorrat="Wasser, Brot, Werbung und Reagenzien.",Anzeige="Fenster, Mini-Modus und Aktionstaste einstellen.",Blacklist="Lokale Sperrliste und persönliche Freunde.",Historie="Einnahmen, Kunden und abgeschlossene Buchungen.",Debug="Chat-Eingang und Sitzungsprotokoll prüfen."}
local removePrompt
local function renderSettings(tab)
 local s=P.db.settings; local b=U.configBody
 if not b then return end
 tab=pageTitle[tab] and tab or "Scanner"
 U.tab=tab; listClear(b)
 U.pageTitle:SetText(pageTitle[tab]); U.pageDesc:SetText(pageDescription[tab])
 for key,nav in pairs(U.nav) do buttonTone(nav,key==tab and "selected" or "quiet") end
 if tab=="Scanner" then
  section(b,"Chatkanäle")
  for _,v in ipairs({{"trade","Handel (inklusive lokalisierter Handelskanäle)"},{"general","Allgemein"},{"whisper","Flüstern"},{"say","Sagen"},{"yell","Schreien"}}) do local k=v[1]; check(b,v[2],s.channels[k],function(x)s.channels[k]=x end) end
  check(b,"Zusätzliche Filter für Angebote und erledigte Anfragen",s.smartScanner,function(x)s.smartScanner=x end)
  section(b,"Scanner testen (keine Einladung)")
  edit(b,"Chatnachricht (Speichern zum Testen)","WTB port OG",function(x)
   local q,why=P.Scan(x,s,false)
   local result=q and ("ERKANNT: "..P.OrderText(q).." ["..q.lang.."]") or ("IGNORIERT: "..why)
   P.Print(result); if U.testResult then U.testResult:SetText(result) end
  end,300)
  U.testResult=borrow(b,"testResult",function() return label(b,"",12,green) end)
  U.testResult:SetText("Ergebnis erscheint hier und im Chat."); place(U.testResult,b,10,b.y,b:GetWidth()-20,38); b.y=b.y+42
  textRow(b,"Chat-Zähler und Fehler im Spielchat anzeigen.","Status",function()P.ScannerStatus()end)
 elseif tab=="Suchbegriffe" then
  section(b,"Ausschlüsse und eigene Suchbegriffe")
  note(b,"Kommagetrennte Wörter / Wortgruppen. Ausschlüsse haben immer Vorrang.")
  edit(b,"Ignorierliste",s.ignore,function(x)s.ignore=x end,1000)
  for _,v in ipairs({{"portal","Portal"},{"water","Wasser"},{"food","Brot"},{"request","Suchabsicht"}}) do local k=v[1]; edit(b,"Zusätzliche Begriffe: "..v[2],s.extra[k],function(x)s.extra[k]=x end,500) end
  section(b,"Stadt-Aliase")
  for _,c in ipairs(P.cities) do local id=c.id; edit(b,P.CityName(id),s.aliases[id],function(x)s.aliases[id]=x end,500) end
 elseif tab=="Sprachen" then
  section(b,"Sprachen für Chat-Erkennung")
  for _,l in ipairs(P.languages) do local k=l[1]; check(b,l[2],s.languages[k] or false,function(x)s.languages[k]=x end) end
  note(b,"Die Benutzeroberfläche dieser Beta ist Deutsch. Nachrichtenvorlagen sind in allen acht Sprachen bearbeitbar.")
 elseif tab=="Nachrichten" then
  section(b,"Vorlagensprache auswählen")
  local lang=U.messageLang or "de"
  local choose=borrow(b,"language",function()
   local r=CreateFrame("Frame",nil,b); r.buttons={}
   for i=1,#P.languages do r.buttons[i]=btn(r,"",100,29,nil) end
   return r
  end)
  place(choose,b,0,b.y,b:GetWidth(),70)
  local width=math.floor((b:GetWidth()-18)/4)
  for i,l in ipairs(P.languages) do
   local id=l[1]; local button=choose.buttons[i]
   button:SetText(l[2]); buttonTone(button,lang==id and "selected" or "quiet")
   place(button,choose,((i-1)%4)*(width+6),math.floor((i-1)/4)*35,width,29)
   button:SetScript("OnClick",function()if safe() then U.messageLang=id; renderSettings("Nachrichten") end end)
  end
  b.y=b.y+75
  note(b,"Der Schalter eines Ereignisses gilt für alle Sprachen. Die Texte gelten jeweils nur für die gewählte Sprache.")
  note(b,"Platzhalter: {name}, {city}, {order}, {price}, {amount}, {quantity}, {water}, {food}, {location}.")
  for _,id in ipairs(P.messageKeys) do messageRow(b,lang,id) end
 elseif tab=="Service" then
  section(b,"Dienste und Automatik")
  for _,v in ipairs({{"portal","Portale"},{"water","Wasser"},{"food","Brot"}}) do local k=v[1]; check(b,v[2],s.services[k],function(x)s.services[k]=x end) end
  check(b,"Eingehenden Handel des aktuellen Kunden öffnen",s.autoOpen,function(x)s.autoOpen=x end)
  check(b,"Bei AFK pausieren",s.pauseAFK,function(x)s.pauseAFK=x end)
  check(b,"Signalton bei Anfrage",s.sound,function(x)s.sound=x end)
  check(b,"Wasser/Brot per Aktionstaste ins Handelsfenster legen",s.fillTrade,function(x)s.fillTrade=x end)
  check(b,"Bediente Kunden per Aktionstaste aus Gruppe entfernen",s.cleanup,function(x)s.cleanup=x; if not x then P.departures={} end end)
  check(b,"Persönliche Freunde kostenlos bedienen",s.allowFriendsFree,function(x)s.allowFriendsFree=x end)
  section(b,"Übungsmodus & Wiederherstellung")
  check(b,"Aufträge beim Einloggen wiederherstellen (Dienst bleibt pausiert)",s.autoRestore,function(x)s.autoRestore=x end)
  textRow(b,"Übungsmodus ohne echte Einladungen, Handel oder Zauber.",P.practice and "Beenden" or "Üben",function()if P.practice then P.StopPractice() else P.StartPractice() end; renderSettings("Service") end)
  textRow(b,"Gespeicherte Aufträge laden; unbezahlte max. 5 Min., bezahlte bleiben erhalten.","Fortsetzen",function()P.ResumeQueue()end)
 elseif tab=="Einladungen" then
  section(b,"Einladungsautomatik")
  check(b,"Automatische Einladungen (alle passenden Aufträge)",s.autoInvite,function(x)s.autoInvite=x; P.Pump() end)
  check(b,"Gleiche Portalziele bevorzugt gruppieren",s.smartGroups,function(x)s.smartGroups=x; P.Pump() end)
  check(b,"Stammkunden und bevorzugte Kunden bei Gleichstand priorisieren",s.preferRegular,function(x)s.preferRegular=x end)
  note(b,"Freie Plätze werden sofort genutzt. Ältere Anfragen haben Vorrang; lokale Bewertung führt nie zu einer automatischen Sperre.")
  check(b,"Einladungstext sofort statt nach Gruppenbeitritt",s.whisperOnInvite,function(x)s.whisperOnInvite=x end)
  check(b,"Anfragen mit unbekanntem Standort automatisch einladen",s.allowUnknownPickup,function(x)s.allowUnknownPickup=x end)
  section(b,"Gruppenplätze & Zeitlimits")
  numeric(b,"Maximale Kunden gleichzeitig (Gruppe + offene Einladungen)",s.batchMax,function(x)s.batchMax=math.floor(x) end,1,4)
  numeric(b,"Abstand zwischen Einladungen in Sekunden",s.inviteSpacing,function(x)s.inviteSpacing=x end,.5,5)
  check(b,"Vor Portal offene Einladungen abwarten (Zahlungsschutz)",s.waitPendingBeforePortal,function(x)s.waitPendingBeforePortal=x end)
  note(b,"Der Einladungsvorgang wartet nicht auf einzelne Antworten, solange Plätze frei sind. Bei deaktiviertem Zahlungsschutz können später beitretende Kunden ein bereits offenes Portal benutzen.")
  numeric(b,"Unbezahlte Anfrage ablaufen lassen (Sekunden)",s.expireSeconds,function(x)s.expireSeconds=math.floor(x) end,65,900)
  numeric(b,"Portal-Countdown (Sekunden)",s.portalSeconds,function(x)s.portalSeconds=math.floor(x) end,30,120)
 elseif tab=="Vorrat" then
  section(b,"Wasser & Brot")
  check(b,"Vorrat im Leerlauf über Aktionstaste auffüllen",s.autoStock,function(x)s.autoStock=x end)
  numeric(b,"Wasservorrat",s.stockWater,function(x)s.stockWater=math.floor(x) end,0,240)
  numeric(b,"Brotvorrat",s.stockFood,function(x)s.stockFood=math.floor(x) end,0,240)
  numeric(b,"Runen-Warnschwelle",s.stockRunes,function(x)s.stockRunes=math.floor(x) end,0,100)
  check(b,"Runenwarnung anzeigen",s.reagentWarning,function(x)s.reagentWarning=x end)
  local stock=P.StockStatus()
  textRow(b,"Vorrat: "..stock.water.." Wasser / "..stock.food.." Brot / "..stock.runes.." Runen")
  textRow(b,"Aktueller Bedarf: "..stock.needWater.." Wasser / "..stock.needFood.." Brot / "..stock.routes.." verschiedene Portalziele")
  section(b,"Werbeprofile")
  local profiles=P.AdvertProfiles()
  for i,profile in ipairs(profiles) do local index=i
   textRow(b,i..". "..profile.name..(s.advertProfile==i and " (aktiv)" or ""),s.advertProfile==i and "Aktiv" or "Auswählen",function()P.SelectAdvertProfile(index); renderSettings("Vorrat")end)
  end
  edit(b,"Name des aktiven Profils",P.AdvertProfileName(),function(x)if x:match("%S") then P.AdvertProfiles()[s.advertProfile].name=x;renderSettings("Vorrat")end end,24)
  check(b,"Im Leerlauf Werbung auf Aktionstaste anbieten",s.advertOnKey,function(x)s.advertOnKey=x end)
  edit(b,"Werbetext ({location}, {portals}, {prices}, {services}, {water}, {food}, {runes})",s.advertText,function(x)s.advertText=x; P.AdvertProfiles() end,255)
  numeric(b,"Werbekanal (angezeigte Kanalnummer)",s.advertChannel,function(x)s.advertChannel=math.floor(x);P.AdvertProfiles()end,1,20)
  note(b,"Rechtsklick auf Werben wechselt das Profil. Gemeinsamer Mindestabstand für alle Profile.")
  numeric(b,"Mindestabstand Werbung (Sekunden)",s.advertInterval,function(x)s.advertInterval=math.floor(x) end,30,3600)
  textRow(b,"Werbung nur durch eigene Eingabe, keine Schleife.","Jetzt senden",function()P.Advertise()end)
  check(b,"Reagenzwirtschaft (manuelle Anzeige frei)",s.reagentMode=="free",function(x)s.reagentMode=x and "free" or "auto" end)
 elseif tab=="Preise" then
  section(b,"Zahlungsmodell")
  check(b,"Freiwilliges Trinkgeld statt Mindestpreis",s.priceMode=="tip",function(x)s.priceMode=x and "tip" or "minimum" end)
  section(b,"Stammkundenrabatt")
  check(b,"Rabatt bei neuen Mindestpreis-Aufträgen",s.loyaltyDiscount,function(x)s.loyaltyDiscount=x end)
  numeric(b,"Ab abgeschlossenen Aufträgen",s.loyaltyOrders,function(x)s.loyaltyOrders=math.floor(x)end,1,100)
  numeric(b,"Rabatt in Prozent",s.loyaltyPercent,function(x)s.loyaltyPercent=x end,0,100)
  numeric(b,"Geschätzter Runenpreis in Silber (0 = unbekannt)",s.runeCost,function(x)s.runeCost=x end,0,10000)
  note(b,"Rabatte gelten nur für neue bzw. noch nicht eingeladene korrigierte Aufträge. Bestehende Preise bleiben fest.")
  section(b,"Preise in Silber")
  for _,c in ipairs(P.cities) do local id=c.id; numeric(b,P.CityName(id),s.prices[id],function(x)s.prices[id]=x end,0,100000) end
  numeric(b,"Wasser pro angefangene 20 Stück",s.prices.water,function(x)s.prices.water=x end,0,100000)
  numeric(b,"Brot pro angefangene 20 Stück",s.prices.food,function(x)s.prices.food=x end,0,100000)
  numeric(b,"Standardmenge Wasser / Brot",s.defaultQty,function(x)s.defaultQty=math.floor(x) end,1,120)
  numeric(b,"Mindestmenge Wasser / Brot",s.minQty,function(x)s.minQty=math.floor(x) end,1,120)
 elseif tab=="Anzeige" then
  section(b,"Tastenkürzel und Ansicht")
  check(b,"Aktionstaste aktivieren (überschreibt temporär vorhandene Belegung)",s.bind,function(x)s.bind=x; P.UpdateBinding() end)
  edit(b,"Taste (z. B. F8, SHIFT-F8)",s.key,function(x)s.key=x:upper():gsub("%s",""); P.UpdateBinding() end,20)
  numeric(b,"Fensterskalierung (0,6 – 1,4)",s.scale,function(x)if safe() then s.scale=x; U.main:SetScale(x); U.config:SetScale(math.min(x,1)) end end,.6,1.4)
  numeric(b,"Deckkraft (0,4 – 1)",s.alpha,function(x)if safe() then s.alpha=x; U.main:SetAlpha(x) end end,.4,1)
  check(b,"Bezahlte Kunden in der Anzeige zuerst",s.sortPaid,function(x)s.sortPaid=x end)
  check(b,"Stammkunden und Wiederkehrer markieren",s.markRegular,function(x)s.markRegular=x end)
  note(b,"Die Sortierung verändert nur die Anzeige, nicht Einladung, Handel oder Zahlungsschutz.")
  check(b,"Mini-Modus",s.mini,function(x)if safe() then s.mini=x; setMini() end end)
  note(b,"Tastenkürzel gilt nur bei geöffnetem und aktivem Dienst. Im Kampf pausiert das Addon.")
 elseif tab=="Blacklist" then
  section(b,"Community-Blacklist")
  if P.CommunityCount then
   local count=P.CommunityCount()
   textRow(b,(P.CommunityFresh() and count.." geprüfte Community-Einträge" or "Keine aktuelle Community-Liste").." · Import über die Windows-App")
   check(b,"Geprüfte Community-Einträge bei Einladungen blockieren",s.communityBlock,function(x)s.communityBlock=x; P.Pump() end)
   note(b,"Nur freigegebene Meldungen; deine persönliche Liste bleibt getrennt. Windows Auto-Sync: 10 Sekunden. /reload exportiert deine Statistik und importiert neue Sperren sowie den zuletzt bestätigten Client-Status.")
   note(b,"Die vollständige Liste kannst du in der Windows-App durchsuchen.")
  end
  section(b,"Persönliche Blacklist")
  note(b,"Lokal gespeichert. Meldungen werden nur nach ausdrücklichem Senden in der Windows-App geteilt.")
  local name,reason
  name=edit(b,"Vollständiger Spielername","",function()end,100)
  reason=edit(b,"Sperrgrund","",function()end,255)
  local addButton=borrow(b,"blockButton",function() return btn(b,"Spieler sperren",160,28,nil,"danger") end)
  addButton:SetScript("OnClick",function()
   local key,full=P.PlayerKey(name:GetText())
   if key then
    local q=P.Find(key)
    if q then removePrompt(q,true,reason:GetText())
    else P.db.blacklist[key]={name=full,reason=reason:GetText(),time=time(),source="local"}; renderSettings("Blacklist") end
   end
  end); place(addButton,b,8,b.y); b.y=b.y+35
  for key,entry in pairs(P.db.blacklist) do local k=key; textRow(b,entry.name.." — "..(entry.reason or ""),"Entsperren",function()P.db.blacklist[k]=nil; renderSettings("Blacklist") end) end
  section(b,"Persönliche Freundesliste")
  local friend=edit(b,"Vollständiger Spielername","",function()end,100)
  textRow(b,"Freund hinzufügen (kostenlos, wenn aktiv).","Hinzufügen",function()
   local k,n=P.PlayerKey(friend:GetText()); if k then P.db.friends[k]={name=n}; renderSettings("Blacklist") end
  end)
  for key,entry in pairs(P.db.friends) do local k=key; textRow(b,entry.name,"Entfernen",function()P.db.friends[k]=nil; renderSettings("Blacklist")end) end

 elseif tab=="Historie" then
  section(b,"Gesamtstatistik")
  local t=P.db.totals; textRow(b,"Gold: "..P.Money(t.copper).." | Portale: "..t.portals.." | Wasser: "..t.water.." | Brot: "..t.food)
  if P.Business then
   local bstat=P.Business(); section(b,"Business-Auswertung seit "..date("%d.%m.%Y",(bstat.since)))
   textRow(b,"Umsatz: "..P.Money(bstat.gross).." | Trinkgeld: "..P.Money(bstat.tips).." | Aufträge: "..bstat.orders)
   textRow(b,"Portale: "..bstat.casts.." | zusätzliche Portalnutzer: "..bstat.shared.." | manuelle Abschlüsse: "..bstat.manual)
   textRow(b,"Einnahmen abgeschlossener Portalaufträge / Portal: "..(bstat.casts>0 and P.Money(bstat.portalRevenue/bstat.casts) or "—"))
   if bstat.pricedCasts>0 then textRow(b,"Geschätzte Runenkosten: "..P.Money(bstat.estimatedCosts).." ("..bstat.pricedCasts.." von "..bstat.casts.." Portalen mit Kostenschätzung)") end
   note(b,"Portalaufträge können zusätzliche Waren enthalten. Runenkosten sind eine Einstellung, kein Nachweis echter Ausgaben.")
   section(b,"Mindestpreis vs. freiwilliges Trinkgeld")
   for _,entry in ipairs({{"minimum","Mindestpreis"},{"tip","Freiwillig"},{"free","Kostenlos"}}) do
    local row=bstat.modes[entry[1]] or {orders=0,gross=0,tips=0}
    textRow(b,entry[2]..": "..row.orders.." Aufträge | Ø "..(row.orders>0 and P.Money(row.gross/row.orders) or "—").." | TG "..P.Money(row.tips))
   end
   section(b,"Ziele seit Beginn der Business-Auswertung")
   local cities={}
   for id,row in pairs(bstat.cities) do cities[#cities+1]={id=id,row=row} end
   table.sort(cities,function(x,y) return x.row.gold>y.row.gold or (x.row.gold==y.row.gold and x.id<y.id) end)
   for _,x in ipairs(cities) do
    local r=x.row; textRow(b,(x.id=="supplies" and "Wasser / Brot" or P.CityName(x.id))..": "..P.Money(r.gold).." | "..r.casts.." Portale | "..r.orders.." Aufträge")
   end
   section(b,"Beste Uhrzeiten nach aktiver Dienstzeit")
   local rates=P.BusinessRates()
   if #rates==0 then note(b,"Mindestens 5 Minuten aktive Dienstzeit je Stunde erforderlich.") end
   for i=1,math.min(5,#rates) do local x=rates[i];textRow(b,x.hour..":00 — "..P.Money(x.rate).."/h | "..math.floor(x.seconds/60).." min aktiv") end
  end
  if P.Analytics then
   local a=P.Analytics(); section(b,"Persönliche Auswertung seit "..date("%d.%m.%Y",a.since))
   note(b,"Einnahmen nach gebuchtem Handel; Tages- und Stundenwerte sind lokale Spielzeit. Trinkgeld wird ab Version 0.5 als Zahlung über dem Mindestpreis erfasst.")
   section(b,"Städte · Einnahmen / Portalanzahl")
   for _,city in ipairs(P.cities) do local id=city.id; textRow(b,P.CityName(id).." — "..P.Money(a.cityGold[id] or 0).." | "..(a.destinations[id] or 0).." Portale") end
   textRow(b,"Nur Wasser / Brot — "..P.Money(a.cityGold.supplies or 0))
   section(b,"Einnahmen nach Stunde")
   for h=0,23 do local key=string.format("%02d",h); if a.hourGold[key] then textRow(b,key..":00 — "..P.Money(a.hourGold[key])) end end
   section(b,"Einnahmen nach Wochentag")
   local days={"Sonntag","Montag","Dienstag","Mittwoch","Donnerstag","Freitag","Samstag"}
   for i,name in ipairs(days) do textRow(b,name.." — "..P.Money(a.weekdayGold[tostring(i-1)] or 0)) end
  end
  section(b,"Kunden · Zahlung, Trinkgeld, Aufträge")
  edit(b,"Spieler suchen",U.customerSearch or "",function(x)U.customerSearch=x;renderSettings("Historie")end,100)
  local customers={}; for _,c in pairs(P.db.customers) do if (c.name or ""):lower():find((U.customerSearch or ""):lower(),1,true) then customers[#customers+1]=c end end
  table.sort(customers,function(a,b)return (a.last or 0)>(b.last or 0) end)
  for i=1,math.min(100,#customers) do local c=customers[i]; local key=P.PlayerKey(c.name); local rating=P.CustomerRating(key)
   textRow(b,c.name.." — "..P.Money(c.paid).." | TG: "..P.Money(c.tips or 0).." | "..(c.orders or 0).." Aufträge",rating,function()P.CycleRating(key);renderSettings("Historie")end)
  end
  note(b,"Bewertung anklicken: Neutral → Bevorzugt → Vorsicht → Neutral. Nur lokal; keine Community-Sperre.")
  section(b,"Letzte 100 Buchungen")
  local names={portal_manual="Portal (manuell)",portal_share_manual="Portal (mitbenutzt, manuell)",manual_complete="Erledigt (manuell)",portal="Portal",portal_share="Portal (mitbenutzt)",trade="Handel"}
  for i=1,math.min(100,#P.db.history) do local h=P.db.history[i]; textRow(b,date("%d.%m %H:%M",h.time).."  "..h.name.."  "..(names[h.kind] or h.kind).."  "..P.Money(h.copper).."  W:"..h.water.." B:"..h.food) end
 elseif tab=="Debug" then
  section(b,"Scannerstatus")
  local stat=P.chatStats
  textRow(b,"Empfangen: "..stat.received.."  |  Geprüft: "..stat.monitored.."  |  Treffer: "..stat.matched.."  |  Neue Kunden: "..stat.queued)
  textRow(b,"Letzter Kanal: "..(stat.lastChannel or "—"))
  textRow(b,"Letztes Ergebnis: "..(stat.lastReason or "Noch kein Chat"),"Aktualisieren",function()renderSettings("Debug")end)
  section(b,"Häufigste Scanner-Ergebnisse dieser Sitzung")
  local reasons={}; for reason,count in pairs(stat.reasons) do reasons[#reasons+1]={reason=reason,count=count} end
  table.sort(reasons,function(a,b)if a.count~=b.count then return a.count>b.count end return a.reason<b.reason end)
  for i=1,math.min(8,#reasons) do local x=reasons[i]; textRow(b,x.reason.." — "..x.count) end
  if stat.lastError then textRow(b,stat.lastError) end
  if P.lastUIError then textRow(b,P.lastUIError) end
  textRow(b,"Vollständigen Scannerstatus im Spielchat anzeigen.","Status",function()P.ScannerStatus()end)
  section(b,"Sitzungsprotokoll")
  textRow(b,"WoW Interface: "..tostring(select(4,GetBuildInfo())).." | Addon "..P.version)
  for _,line in ipairs(P.debugLines) do textRow(b,line) end
 end
 b:SetHeight(math.max(400,b.y+12)); U.configScroll:SetVerticalScroll(0)
end
function P.OpenSettings(tab)
 if not safe() then return end
 U.config:Show(); renderSettings(tab or U.tab or "Scanner")
end
removePrompt=function(q,black,reason)
 if not safe() or not q or P.practice or P.Find(q.key)~=q then return end
 if P.OrderBusy(q) then P.Print("Erst Handel / Zauber abschließen."); return end
 if not black and not P.HasSettlement(q) then P.Remove(q,false); return end
 U.pendingRemove=q; U.pendingBlack=black
 U.confirmTitle:SetText(black and "Spieler auf die Blacklist?" or "Bezahlten Auftrag verwerfen?")
 U.confirmName:SetText(q.name.." · "..P.OrderText(q))
 U.confirmWarn:SetText(P.HasSettlement(q) and ("Achtung: "..P.Money(q.paid).." erhalten · "..q.deliveredWater.." Wasser / "..q.deliveredFood.." Brot geliefert. Buchungen bleiben bestehen.") or "Der Spieler wird nur lokal gesperrt.")
 U.reasonBox:SetShown(black); U.reasonLabel:SetShown(black); U.reasonBox:SetText(reason or "")
 U.confirmButton:SetText(black and "Sperren" or "Verwerfen")
 U.confirm:SetHeight(black and 218 or 178)
 U.confirm:Show()
end
local function editorOptions()
 local e=U.editor
 for city,b in pairs(e.cities) do buttonTone(b,e.city==city and "selected" or "quiet") end
end
function P.OpenOrderEditor(q)
 if not safe() or not q or P.practice or P.Find(q.key)~=q then return end
 local e=U.editor; e.q=q; e.city=q.city or ""
 e.name:SetText(q.name); e.rating:SetText(P.CustomerRating(q.key)); e.received:SetText("Erhalten: "..P.Money(q.paid).."  ·  Geliefert: "..q.deliveredWater.." W / "..q.deliveredFood.." B")
 e.water:SetText(q.water); e.food:SetText(q.food); e.price:SetText(string.format("%.2f",P.Price(q)/100))
 
 e.feedback:SetText(P.HasSettlement(q) and "Preis bleibt nach Zahlung / Lieferung fest." or "Einzelauftrag ändern; keine automatische neue Preisnachricht.")
 editorOptions(); e:Show()
end
function P.BuildUI()
 local f=panel(UIParent,base[1],base[2],base[3],.98); U.main=f
 f:SetSize(760,448); f:SetPoint("CENTER"); f:SetFrameStrata("MEDIUM"); f:SetScale(P.db.settings.scale); f:SetAlpha(P.db.settings.alpha); draggable(f)
 U.top=place(label(f,"One Pull Portal",21,ink),f,16,13,225,28)
 U.badge=panel(f,.065,.18,.16,1); place(U.badge,f,246,15,104,26)
 U.badgeDot=stripe(U.badge,9,10,6,6,green)
 U.statusdot=place(label(U.badge,"PAUSE",11,muted),U.badge,22,4,78,18)
 U.syncBadge=panel(f,.065,.13,.16,1); place(U.syncBadge,f,360,15,175,26)
 U.syncDot=stripe(U.syncBadge,9,10,6,6,muted)
 U.syncText=place(label(U.syncBadge,"Sync: kein Status",11,muted),U.syncBadge,22,4,150,18); U.syncText:SetMaxLines(1)
 U.syncBadge:EnableMouse(true)
 U.syncBadge:SetScript("OnEnter",function(self)
  GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:SetText("One Pull Portal Sync")
  local t=P.ClientStatusText(); GameTooltip:AddLine(t,1,1,1,true)
  GameTooltip:AddLine("Letzter beim Laden gelesener Status, keine Live-Verbindung.",.72,.78,.85,true)
  GameTooltip:AddLine("Windows synchronisiert bei Auto-Sync alle 10 Sekunden. /reload übernimmt neue Daten und exportiert deine Statistik.",.72,.78,.85,true); GameTooltip:Show()
 end)
 U.syncBadge:SetScript("OnLeave",function()GameTooltip:Hide()end)
 U.start=btn(f,"Start",65,28,function()if P.practice then P.StopPractice() end; P.SetActive(not P.active)end,"primary"); U.start:SetPoint("TOPRIGHT",f,"TOPRIGHT",-150,-12)
 U.settings=btn(f,"Optionen",72,28,function()P.OpenSettings()end); U.settings:SetPoint("TOPRIGHT",f,"TOPRIGHT",-72,-12)
 local mini=btn(f,"–",28,28,function()if safe() then P.db.settings.mini=not P.db.settings.mini; setMini() end end,"quiet"); mini:SetPoint("TOPRIGHT",f,"TOPRIGHT",-40,-12)
 local close=btn(f,"X",27,28,function()if safe() then P.SetActive(false); f:Hide() end end,"quiet"); close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-9,-12)
 U.stats=CreateFrame("Frame",nil,f); place(U.stats,f,12,54,736,61)
 U.statVals={}
 for i,title in ipairs({"Einnahmen heute","Portale heute","Gold pro Stunde","Wasser / Brot"}) do
  local tint=i==1 and gold or i==2 and purple or i==3 and green or ink
  local card=panel(U.stats,.075,.096,.137,1); place(card,U.stats,(i-1)*186,0,178,61)
  stripe(card,0,0,178,2,tint)
  place(label(card,title,11,muted),card,12,9,154,16)
  U.statVals[i]=place(label(card,"—",21,tint),card,12,29,154,26)
 end
 U.body=panel(f,.063,.078,.112,1); place(U.body,f,12,126,736,228)
 U.queueTitle=place(label(U.body,"Aktuelle Kunden (0)",16,ink),U.body,11,8,300,23)
 U.groupText=place(label(U.body,"",12,muted),U.body,322,10,400,20); U.groupText:SetJustifyH("RIGHT")
 local cols={{"Kunde (klickbar)",8,166},{"Bestellung",176,170},{"Zahlung",350,90},{"Status",443,122},{"Aktion",570,108}}
 for _,c in ipairs(cols) do place(label(U.body,c[1],11,muted),U.body,c[2]+10,37,c[3],16) end
 U.rosterScroll,U.rosterBody=makeScroll(U.body,8,54,710,168)
 U.empty=place(label(U.rosterBody,"Warte auf Anfragen …",16,muted),U.rosterBody,12,56,660,30); U.empty:SetJustifyH("CENTER")
 U.recover=place(btn(U.body,"Gespeicherte Aufträge laden",240,29,function()P.ResumeQueue()end,"primary"),U.body,248,172); U.recover:SetFrameLevel(U.body:GetFrameLevel()+10); U.recover:Hide()
 U.rows={}
 for i=1,30 do
  local r=panel(U.rosterBody,.087,.113,.155,1); place(r,U.rosterBody,0,(i-1)*42,686,40)
  r.stripe=stripe(r,0,0,3,40,muted)
  r.n=place(label(r,"",12,ink),r,10,3,162,16); r.n:SetMaxLines(1)
  r.details=btn(r,"",162,17,nil,"quiet"); place(r.details,r,8,2); r.details:SetBackdropColor(0,0,0,0); r.details:SetBackdropBorderColor(0,0,0,0); r.details.caption:Hide()
  r.n:SetDrawLayer("OVERLAY",2)
  r.loc=place(label(r,"",10,muted),r,10,20,162,14); r.loc:SetMaxLines(1)
  r.o=place(label(r,"",12,ink),r,176,3,168,34); r.o:SetWordWrap(true); r.o:SetMaxLines(2)
  r.pay=place(label(r,"",12,gold),r,350,3,88,16)
  r.paid=place(label(r,"",10,muted),r,350,20,88,14)
  r.state=place(label(r,"",11,muted),r,443,3,122,33); r.state:SetWordWrap(true); r.state:SetMaxLines(2)
  r.done=btn(r,"Fertig",47,26,nil,"primary"); place(r.done,r,570,7)
  r.skip=btn(r,"−",27,26,nil,"quiet"); place(r.skip,r,621,7)
  r.b=btn(r,"X",27,26,nil,"danger"); place(r.b,r,651,7)
  -- A payment, invite or refresh can reorder rows between mouse-down and
  -- click. Never perform a destructive action on the newly occupying row.
  local function bindRow(button,action)
   button:SetScript("OnMouseDown",function()button.captured=true; button.capturedOrder=r.q end)
   button:SetScript("OnClick",function()
    local picked=button.captured and button.capturedOrder or r.q
    local valid=(not button.captured or button.capturedOrder==r.q)
    button.captured=nil; button.capturedOrder=nil
    if valid and picked and not P.practice and safe() and P.Find(picked.key)==picked then action(picked) end
   end)
  end
  bindRow(r.details,P.OpenOrderEditor); bindRow(r.done,P.ManualComplete); bindRow(r.skip,function(q)removePrompt(q,false)end); bindRow(r.b,function(q)removePrompt(q,true)end)
  r.done:SetScript("OnEnter",function(self)
   GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText("Auftrag manuell abschließen")
   GameTooltip:AddLine(r.q and r.q.city and "Portal als gemacht buchen und Kunden aus der Liste entfernen." or "Auftrag erledigt – Kunden aus der Liste entfernen.",1,1,1,true)
   GameTooltip:AddLine("Nur bestätigte Zahlungen werden als Einnahmen erfasst.",.72,.78,.85,true); GameTooltip:Show()
  end)
  r.done:SetScript("OnLeave",function()GameTooltip:Hide()end)
  r.b:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText("Auf die persönliche Blacklist"); GameTooltip:Show() end)
  r.b:SetScript("OnLeave",function()GameTooltip:Hide()end)
  r.skip:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_RIGHT"); GameTooltip:SetText("Anfrage überspringen"); GameTooltip:AddLine("Bezahlte oder belieferte Aufträge erfordern eine Bestätigung.",.72,.78,.85,true); GameTooltip:Show() end)
  r.skip:SetScript("OnLeave",function()GameTooltip:Hide()end)
  r:EnableMouse(true)
  r:SetScript("OnEnter",function(self)
   if not r.q then return end
   GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:SetText(r.q.name)
   GameTooltip:AddLine(r.q.inviteError or r.q.raw or r.q.status or "",1,1,1,true)
   local c,tier=P.CustomerInfo(r.q)
   local rating=P.CustomerRating(r.q.key); if rating~="Neutral" then GameTooltip:AddLine("Lokale Bewertung: "..rating,.72,.78,.85,true) end
   if (r.q.quoteDiscount or 0)>0 then GameTooltip:AddLine("Stammkundenrabatt: "..r.q.quoteDiscount.."% ("..P.Money(r.q.quoteOriginal or 0).." → "..P.Money(P.Price(r.q))..")",.38,.88,.72,true) end
   if c and tier then GameTooltip:AddLine(tier.." · "..(c.orders or 0).." abgeschlossene Aufträge",.75,.65,1,true); GameTooltip:AddLine("Historie: "..P.Money(c.paid or 0).." bezahlt · "..P.Money(c.tips or 0).." Trinkgeld",.72,.78,.85,true) end
   local e=P.CommunityEntry and P.CommunityEntry(r.q.key); if e then GameTooltip:AddLine("Geprüfte Community-Meldung: "..e.reason,1,.75,.3,true) end; GameTooltip:Show()
  end)
  r:SetScript("OnLeave",function()GameTooltip:Hide()end)
  r.details:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:SetText("Auftrag bearbeiten"); GameTooltip:AddLine("Ziel, Warenmenge und Einzelpreis korrigieren.",.72,.78,.85,true); GameTooltip:Show() end)
  r.details:SetScript("OnLeave",function()GameTooltip:Hide()end)
  r:Hide(); U.rows[i]=r
 end
 U.status=place(label(f,"Pausiert",11,muted),f,14,420,620,20); U.status:SetMaxLines(1)
 U.version=place(label(f,"v"..P.version,10,muted),f,640,420,106,20); U.version:SetJustifyH("RIGHT")
 U.miniKey=place(label(f,"",12,gold),f,14,55,322,37)
 U.advert=btn(f,"Werben",164,44,function(_,button)
  if not safe() then return end
  if button=="RightButton" then P.SelectAdvertProfile(P.db.settings.advertProfile%3+1); return end
  if P.CanWork() and not P.practice and P.AdvertReady() then P.Advertise() end
 end,"advert")
 U.advert:RegisterForClicks("LeftButtonUp","RightButtonUp")
 U.advert:SetScript("OnEnter",function(self)
  GameTooltip:SetOwner(self,"ANCHOR_TOP"); GameTooltip:SetText("Service bewerben · "..P.AdvertProfileName())
  GameTooltip:AddLine("Rechtsklick: nächstes Werbeprofil",.72,.78,.85,true)
  GameTooltip:AddLine("Sendet deinen Werbetext einmalig in Kanal "..P.db.settings.advertChannel..".",1,1,1,true)
  GameTooltip:AddLine("Text, Kanal und Mindestabstand: Optionen > Vorrat & Werbung.",.72,.78,.85,true)
  if not P.CanWork() or P.practice then GameTooltip:AddLine("Dienst zuerst starten.",1,.75,.3,true)
  elseif not P.AdvertReady() then GameTooltip:AddLine("Bereit in "..P.AdvertRemaining().." Sekunden.",1,.75,.3,true) end
  GameTooltip:Show()
 end)
 U.advert:SetScript("OnLeave",function()GameTooltip:Hide()end)
 local action=CreateFrame("Button","OnePullPortalActionButton",f,"SecureActionButtonTemplate")
 U.action=action; action:SetFrameLevel(f:GetFrameLevel()+20); actionSkin(action); action:RegisterForClicks("AnyUp","AnyDown"); action:SetAttribute("useOnKeyDown",false)
 action.text=action:CreateFontString(nil,"OVERLAY","GameFontHighlightLarge"); action.text:SetPoint("CENTER")
 action:HookScript("PreClick",function(self,_,down)
  if down then return end
  if self.kind=="portal" or self.kind=="conjure" then
   -- Revalidate at the actual keypress; don't execute a stale spell choice.
   local kind,_,id=P.Action()
   local batch=kind=="portal" and P.PortalBatch() or nil
   if kind~=self.kind or id~=self.spell or (kind=="portal" and not batch) or not P.CanWork() or P.practice or P.cast then
    self:SetAttribute("type",nil); self:SetAttribute("spell",nil); self.kind="none"; self.spell=nil
    return
   end
   P.cast={id=id,kind=kind,q=P.Current(),batch=batch,at=GetTime()}
  end
 end)
 action:HookScript("PostClick",function(self,_,down)
  if down then return end
  if self.kind~="portal" and self.kind~="conjure" and self.kind~="none" then P.ManualAction(self.kind) else P.Refresh() end
 end)
 if RegisterStateDriver then RegisterStateDriver(action,"visibility","[combat] hide; show") end
 local cfg=panel(UIParent,base[1],base[2],base[3],.99); U.config=cfg
 cfg:SetSize(828,594); cfg:SetPoint("CENTER"); cfg:SetFrameStrata("DIALOG"); cfg:SetScale(math.min(P.db.settings.scale,1)); draggable(cfg)
 place(label(cfg,"One Pull Portal",20,ink),cfg,16,14,260,26)
 local cx=btn(cfg,"X",28,28,function()showFrame(cfg,false)end,"quiet"); cx:SetPoint("TOPRIGHT",-12,-12)
 local side=panel(cfg,.055,.073,.105,1); place(side,cfg,12,52,174,530)
 U.nav={}; local y=10
 for _,group in ipairs({
  {"ERKENNUNG",{{"Scanner","Scanner"},{"Suchbegriffe","Suchbegriffe & Ziele"},{"Sprachen","Sprachen"},{"Nachrichten","Nachrichten"}}},
  {"SERVICE",{{"Service","Dienst & Handel"},{"Einladungen","Einladungen"},{"Preise","Preise & Mengen"},{"Vorrat","Vorrat & Werbung"},{"Anzeige","Anzeige & Tasten"}}},
  {"VERWALTUNG",{{"Blacklist","Blacklist & Freunde"},{"Historie","Kunden & Statistik"},{"Debug","Diagnose"}}}
 }) do
  place(label(side,group[1],10,muted),side,10,y,150,15); y=y+19
  for _,entry in ipairs(group[2]) do
   local tab=entry[1]; local nav=btn(side,entry[2],154,29,function()if safe() then renderSettings(tab)end end,"quiet")
   U.nav[tab]=place(nav,side,10,y); nav.caption:ClearAllPoints(); nav.caption:SetPoint("LEFT",nav,"LEFT",10,0); nav.caption:SetJustifyH("LEFT"); y=y+33
  end
  y=y+8
 end
 U.pageTitle=place(label(cfg,"Scanner",21,ink),cfg,204,53,581,28)
 U.pageDesc=place(label(cfg,"",12,muted),cfg,204,85,581,22)
 U.configScroll,U.configBody=makeScroll(cfg,204,111,600,463)
 cfg:Hide()
 local confirm=panel(UIParent,base[1],base[2],base[3],1); U.confirm=confirm; confirm:SetSize(430,218); confirm:SetPoint("CENTER"); confirm:SetFrameStrata("FULLSCREEN_DIALOG"); draggable(confirm)
 U.confirmTitle=place(label(confirm,"",17,gold),confirm,16,12,394,26)
 U.confirmName=place(label(confirm,"",13,ink),confirm,16,42,394,24)
 U.confirmWarn=place(label(confirm,"",12,muted),confirm,16,68,394,52); U.confirmWarn:SetWordWrap(true)
 U.reasonLabel=place(label(confirm,"Optionaler Sperrgrund",12,muted),confirm,16,122,390,16)
 U.reasonBox=field(confirm,200); place(U.reasonBox,confirm,16,144,394,27)
 U.confirmButton=btn(confirm,"Sperren",189,30,function()
  if not safe() or not U.pendingRemove then return end
  local ok,why=P.Remove(U.pendingRemove,U.pendingBlack,U.reasonBox:GetText(),true)
  if not ok then P.Print(why) end
  U.pendingRemove=nil; U.reasonBox:ClearFocus(); confirm:Hide()
  if U.config:IsShown() and U.tab=="Blacklist" then renderSettings("Blacklist") end
 end,"danger"); U.confirmButton:SetPoint("BOTTOMLEFT",16,12)
 local cancel=btn(confirm,"Abbrechen",189,30,function()U.pendingRemove=nil; U.reasonBox:ClearFocus(); confirm:Hide()end); cancel:SetPoint("BOTTOMRIGHT",-16,12)
 confirm:Hide()
 local e=panel(UIParent,base[1],base[2],base[3],1); U.editor=e
 e:SetSize(450,344); e:SetPoint("CENTER"); e:SetFrameStrata("FULLSCREEN_DIALOG"); draggable(e)
 place(label(e,"Auftrag bearbeiten",18,ink),e,16,12,370,26)
 place(btn(e,"X",27,27,function()e:Hide()end,"quiet"),e,407,12)
 e.name=place(label(e,"",15,purple),e,16,44,290,21)
 e.rating=place(btn(e,"Neutral",110,24,function()if safe() and e.q and P.Find(e.q.key)==e.q then e.rating:SetText(P.CycleRating(e.q.key)); P.Refresh()end end,"quiet"),e,322,42)
 e.received=place(label(e,"",12,green),e,16,70,414,20)
 place(label(e,"Portalziel",12,muted),e,16,97,414,16)
 e.cities={}
 local i=0
 for _,c in ipairs(P.cities) do
  if c.faction==UnitFactionGroup("player") then
   local id=c.id
   local button=btn(e,P.CityName(id),99,29,function()e.city=id; editorOptions()end); e.cities[id]=button
   place(button,e,16+i*104,119); i=i+1
  end
 end
 e.cities[""]=place(btn(e,"Kein Portal",99,29,function()e.city="";editorOptions()end),e,328,119)
 for j,entry in ipairs({{"water","Wasser (Stück)"},{"food","Brot (Stück)"},{"price","Preis (Silber)"}}) do
  local x=16+(j-1)*140; place(label(e,entry[2],12,muted),e,x,163,132,17)
  e[entry[1]]=place(field(e,12),e,x,185,132,29)
 end
 e.feedback=place(label(e,"",12,muted),e,16,226,418,49); e.feedback:SetWordWrap(true)
 place(btn(e,"Einladung erneut versuchen",204,29,function()
  if safe() and e.q and P.Find(e.q.key)==e.q then
   if P.CanInvite(e.q,true) then P.Invite(e.q,true); e.feedback:SetText("Einladung angefragt.") else e.feedback:SetText("Einladung gerade nicht möglich: Gruppe, Reichweite oder Wartezeit prüfen.") end
  end
 end,"quiet"),e,16,283)
 place(btn(e,"Auftrag speichern",204,29,function()
  if not safe() then return end
  local q=e.q; local w=tonumber(e.water:GetText()); local f=tonumber(e.food:GetText()); local money=tonumber((e.price:GetText():gsub(",",".")))
  local price=money and math.floor(money*100+.5)
  local ok,why=P.EditOrder(q,e.city,w,f,price)
  if ok then
   
   e:Hide(); P.Refresh()
  else e.feedback:SetText(why) end
 end,"primary"),e,232,283)
 place(label(e,"Änderungen werden nur mit „Auftrag speichern“ übernommen.",10,muted),e,16,320,418,18)
 e:Hide()
 SLASH_ONEPULLPORTAL1="/opp"; SLASH_ONEPULLPORTAL2="/onepullportal"
 SlashCmdList.ONEPULLPORTAL=function(msg)
  if msg=="status" then P.ScannerStatus(); return end
  if not safe() then return end
  if msg=="on" then f:Show(); P.SetActive(true)
  elseif msg=="off" then P.SetActive(false)
  elseif msg=="settings" then P.OpenSettings()
  elseif msg=="mini" then P.db.settings.mini=not P.db.settings.mini; setMini()
  elseif msg=="debug" then P.OpenSettings("Debug")
  elseif msg=="practice" then if P.practice then P.StopPractice() else P.StartPractice() end
  elseif msg=="resume" then P.ResumeQueue()
  elseif msg=="ad" then P.Advertise()
  elseif msg:sub(1,5)=="test " then local q,why=P.Scan(msg:sub(6),P.db.settings,false); P.Print(q and ("ERKANNT: "..P.OrderText(q)) or ("IGNORIERT: "..why))
  else f:Show(); P.UpdateBinding(); P.Refresh() end
 end
 if Minimap then
  local m=btn(Minimap,"OP",30,24,nil); m:SetPoint("BOTTOMLEFT",Minimap,"BOTTOMLEFT",-7,7)
  m:SetFrameStrata("MEDIUM"); m:SetFrameLevel(Minimap:GetFrameLevel()+8); m:RegisterForClicks("LeftButtonUp","RightButtonUp")
  m:SetScript("OnClick",function(_,button)
   if not safe() then return end
   if button=="RightButton" then P.OpenSettings() else f:Show(); P.UpdateBinding(); P.Refresh() end
  end)
  m:SetScript("OnEnter",function(self) GameTooltip:SetOwner(self,"ANCHOR_LEFT"); GameTooltip:SetText("One Pull Portal"); GameTooltip:AddLine("Links: Menü · Rechts: Einstellungen",1,1,1); GameTooltip:Show() end)
  m:SetScript("OnLeave",function()GameTooltip:Hide()end)
 end
 setMini(); P.Refresh()
end
function P.Draw()
 if not U.main or InCombatLockdown() then return end
 local s=P.db.settings
 if P.cast and GetTime()-P.cast.at>12 then P.cast=nil end
 local today=P.db.days[date("%Y-%m-%d")] or {}
 U.statVals[1]:SetText(P.Money(today.copper or 0)); U.statVals[2]:SetText(today.portals or 0)
 local dt=P.SessionSeconds()
 U.statVals[3]:SetText(dt>=60 and P.Money(P.sessionCopper*3600/dt) or "—")
 local inventory=P.StockStatus()
 U.statVals[4]:SetText(inventory.water.." / "..inventory.food)
 color(U.statVals[4],(inventory.waterLow or inventory.foodLow) and gold or ink)
 if inventory.runeLow then U.status:SetTextColor(gold[1],gold[2],gold[3]) else color(U.status,muted) end
 local state=P.practice and "ÜBUNG" or P.active and (P.CanWork() and "AKTIV" or "AFK") or "PAUSE"
 local tint=P.practice and purple or state=="AKTIV" and green or state=="AFK" and gold or muted
 local syncText,syncState=P.ClientStatusText()
 local syncColor=syncState=="ok" and green or syncState=="offline" and red or syncState=="stale" and gold or muted
 U.syncText:SetText(syncText); color(U.syncText,syncColor)
 U.syncDot:SetBackdropColor(syncColor[1],syncColor[2],syncColor[3],1); U.syncDot:SetBackdropBorderColor(syncColor[1],syncColor[2],syncColor[3],1)
 U.start:SetText(P.active and "Pause" or "Start"); buttonTone(U.start,P.active and "quiet" or "primary")
 U.statusdot:SetText(state); color(U.statusdot,tint)
 U.badge:SetBackdropColor(tint[1]*.18,tint[2]*.18,tint[3]*.18,1)
 U.badgeDot:SetBackdropColor(tint[1],tint[2],tint[3],1)
 U.badgeDot:SetBackdropBorderColor(tint[1],tint[2],tint[3],1)

 local q=P.Current()
 local list=P.DisplayQueue()
 local joined,pending=P.practice and 0 or GetNumSubgroupMembers(),0
 if not P.practice then joined,pending=P.InviteCounts() end
 local paidCount=0; for _,item in ipairs(list) do if (item.paid or 0)>0 and item.paid>=P.Price(item) then paidCount=paidCount+1 end end
 U.queueTitle:SetText("Kunden "..#list.."  ·  Bezahlt "..paidCount)
 U.groupText:SetText("Gruppe "..joined.."/4  ·  "..pending.." Einladungen offen")
 if #list==0 then U.empty:Show(); U.empty:SetText(P.practice and "Übungsmodus" or P.active and "Warte auf neue Anfragen …" or "Scanner pausiert – zum Starten oben klicken") else U.empty:Hide() end
 local recoverable=not P.practice and #list==0 and #P.Recoverable() or 0
 U.recover:SetShown(recoverable>0); if recoverable>0 then U.empty:SetText(recoverable.." gespeicherte Aufträge verfügbar.") end
 local h=math.max(168,#list*42)
 U.rosterBody:SetHeight(h)
 local scroll=U.rosterScroll:GetVerticalScroll()
 if type(scroll)=="number" and scroll>math.max(0,h-168) then U.rosterScroll:SetVerticalScroll(math.max(0,h-168)) end
 for i,r in ipairs(U.rows) do
  local item=list[i]; r.q=item; r:SetShown(item~=nil)
  if item then
   local range=P.practice and "unknown" or P.Location(item)
   local status,tone=P.InviteStatus(item)
   local tint=tone=="green" and green or tone=="red" and red or tone=="amber" and gold or tone=="purple" and purple or muted
   local _,tier=P.CustomerInfo(item)
   r.n:SetText((s.markRegular and tier and (tier=="Stammkunde" and "* " or "+ ") or "")..item.name); color(r.n,s.markRegular and tier and purple or ink); r.o:SetText(P.OrderText(item))
   local location=P.locationLabels[range] or ""
   if s.markRegular and tier and range=="unknown" then location=tier end
   r.loc:SetText(location)
   color(r.loc,range=="trade" and green or range=="far" and {1,.42,.42} or (s.markRegular and tier and range=="unknown" and purple or muted))
   if P.CommunityEntry and P.CommunityEntry(item.key) then r.loc:SetText("Community-Hinweis"); color(r.loc,gold) end
   r.pay:SetText(P.Money(item.paid))
   local payment,paid=P.PaymentState(item)
   r.paid:SetText(payment); color(r.paid,paid and green or P.Price(item)==0 and muted or gold)
   r.state:SetText(status); color(r.state,tint)
   r.stripe:SetBackdropColor(tint[1],tint[2],tint[3],1); r.stripe:SetBackdropBorderColor(tint[1],tint[2],tint[3],1)
   r:SetBackdropColor(item==q and .095 or .073,item==q and .145 or .095,item==q and .18 or .135,1)
   r:SetBackdropBorderColor(item==q and .19 or border[1],item==q and .39 or border[2],item==q and .40 or border[3],1)
   r.done:SetShown(not P.practice); r.skip:SetShown(not P.practice); r.b:SetShown(not P.practice)
  end
 end
 local timer=P.portalUntil and P.portalUntil>GetTime() and (" · "..P.CityName(P.portalCity).." "..math.ceil(P.portalUntil-GetTime()).."s") or ""
 U.status:SetText((P.practice and "Übungsmodus" or P.active and (P.CanWork() and "Scanner aktiv" or "AFK-Pause") or "Scanner pausiert").."  |  "..(s.channels.trade and "Handel 2" or "")..(s.channels.whisper and " · Flüstern" or "").."  |  ".."Chat "..P.chatStats.monitored.." / Treffer "..P.chatStats.matched.."  |  "..P.PortalReagentText()..timer)
 U.miniKey:SetText((q and P.OrderText(q) or "Keine Anfrage").."  ·  "..P.Money(today.copper or 0))
 local kind,txt,id=P.Action()
 if P.cast then kind,txt,id="none","Zauber läuft …",nil end
 if U.action.kind~=kind or U.action.spell~=id then
  U.action.kind=kind; U.action.spell=id
  U.action:SetAttribute("type",id and "spell" or nil); U.action:SetAttribute("spell",id)
 end
 local remaining=P.AdvertRemaining()
 local canAdvert=P.CanWork() and not P.practice and remaining==0
 U.advert:SetText(remaining>0 and ("Werben · "..string.format("%d:%02d",math.floor(remaining/60),remaining%60)) or "Werben")
 buttonTone(U.advert,canAdvert and "advert" or "quiet")
 U.action.text:SetText((s.bind and s.key.." · " or "")..txt)
 U.action:GetNormalTexture():SetVertexColor(kind=="none" and .11 or .09,kind=="none" and .15 or .34,kind=="none" and .20 or .29)
end
