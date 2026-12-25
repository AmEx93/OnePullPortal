using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace OnePullPortalSync {
    static class Json {
        public static JavaScriptSerializer Serializer() { return new JavaScriptSerializer { MaxJsonLength = 4000000, RecursionLimit = 32 }; }
        public static Dictionary<string,object> Obj(object value) { return value as Dictionary<string,object> ?? new Dictionary<string,object>(); }
        public static object Get(Dictionary<string,object> d,string key) { object v; return d.TryGetValue(key,out v)?v:null; }
        public static string Str(Dictionary<string,object> d,string key) { return Convert.ToString(Get(d,key),CultureInfo.InvariantCulture)??""; }
        public static long Num(Dictionary<string,object> d,string key) { try { return Convert.ToInt64(Get(d,key),CultureInfo.InvariantCulture); } catch { return 0; } }
        public static bool Flag(Dictionary<string,object> d,string key) { return Get(d,key) is bool && (bool)Get(d,key); }
        public static IEnumerable<object> Arr(object value) { var a=value as System.Collections.IEnumerable; return a==null || value is string ? Enumerable.Empty<object>() : a.Cast<object>(); }
    }
    // Reads only the explicit export table. Never executes saved Lua or reads credentials.
    sealed class LuaExport {
        readonly string src; int i, nodes;
        LuaExport(string input,int start) { src=input;i=start; }
        void Space() { while(i<src.Length) { if(char.IsWhiteSpace(src[i])) {i++;continue;} if(i+1<src.Length&&src[i]=='-'&&src[i+1]=='-') {while(i<src.Length&&src[i]!='\n')i++;continue;} break;} }
        char Peek() { Space();return i<src.Length?src[i]:'\0'; }
        void Need(char c) { Space(); if(i>=src.Length||src[i++]!=c)throw new FormatException("Lua-Export unvollständig."); }
        object Value(int depth) {
            if(depth>10||++nodes>12000)throw new FormatException("Lua-Export zu groß.");
            char c=Peek();
            if(c=='{')return Table(depth+1);
            if(c=='"'||c=='\'')return StringValue();
            int start=i;while(i<src.Length&&(char.IsLetterOrDigit(src[i])||src[i]=='-'||src[i]=='_'||src[i]=='.'))i++;
            if(start==i)throw new FormatException("Unerwarteter Lua-Wert.");
            string token=src.Substring(start,i-start);long n;
            if(long.TryParse(token,NumberStyles.Integer,CultureInfo.InvariantCulture,out n))return n;
            if(token=="true")return true;if(token=="false")return false;if(token=="nil")return null;
            throw new FormatException("Unzulässiger Lua-Ausdruck.");
        }
        string StringValue() {
            char quote=src[i++];var s=new StringBuilder();
            while(i<src.Length) {
                char c=src[i++];if(c==quote)return s.ToString();
                if(c=='\\') {
                    if(i>=src.Length)break;c=src[i++];
                    if(c=='n')s.Append('\n');else if(c=='r')s.Append('\r');else if(c=='t')s.Append('\t');
                    else if(char.IsDigit(c)) {int n=c-'0',k=1;while(k<3&&i<src.Length&&char.IsDigit(src[i])){n=n*10+src[i++]-'0';k++;}if(n>255)throw new FormatException("Ungültiges Lua-Escape.");s.Append((char)n);}
                    else if(c=='\\'||c=='"'||c=='\'')s.Append(c);else throw new FormatException("Unbekanntes Lua-Escape.");
                } else s.Append(c);
                if(s.Length>5000)throw new FormatException("Lua-String zu lang.");
            }
            throw new FormatException("Lua-String unvollständig.");
        }
        Dictionary<string,object> Table(int depth) {
            Need('{');var d=new Dictionary<string,object>();int implicitIndex=1;
            while(Peek()!='}') {
                if(Peek()=='\0')throw new FormatException("Lua-Tabelle unvollständig.");
                string key;
                if(Peek()=='['){Need('[');key=Convert.ToString(Value(depth),CultureInfo.InvariantCulture);Need(']');Need('=');}
                else { key=(implicitIndex++).ToString(CultureInfo.InvariantCulture); }
                d[key]=Value(depth);
                char c=Peek();if(c==','||c==';')i++;else if(c!='}')throw new FormatException("Lua-Trennzeichen fehlt.");
            }
            Need('}');return d;
        }
        public static Dictionary<string,object> Parse(string content) {
            Match m=Regex.Match(content,@"(?m)^OnePullPortalSyncDB\s*=\s*");
            if(!m.Success)return null;
            return Json.Obj(new LuaExport(content,m.Index+m.Length).Value(0));
        }
    }
    sealed class LocalData {
        public readonly List<object> Streams=new List<object>();
        public readonly SortedSet<string> Candidates=new SortedSet<string>(StringComparer.CurrentCultureIgnoreCase);
        public int ExportCount,Skipped;
        public long Portals,Water,Food;
        public static LocalData Read(string wow) {
            var result=new LocalData();var ids=new HashSet<string>();
            string root=Path.Combine(wow,"WTF","Account");
            if(!Directory.Exists(root))return result;
            foreach(string account in Directory.GetDirectories(root).Take(100)) {
                string path=Path.Combine(account,"SavedVariables","OnePullPortal.lua");
                if(!File.Exists(path))continue;
                try {
                    string content;
                    using(var f=new FileStream(path,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete)) {
                        if(f.Length>16*1024*1024)throw new FormatException("Export zu groß.");
                        using(var rd=new StreamReader(f,Encoding.UTF8,true))content=rd.ReadToEnd();
                    }
                    var d=LuaExport.Parse(content);
                    if(d==null||Json.Num(d,"schema")!=1)continue;
                    string id=Json.Str(d,"id");
                    if(!Regex.IsMatch(id,@"^[A-Za-z0-9_-]{12,96}$")||!ids.Add(id))continue;
                    long p=Metric(d,"portals"),w=Metric(d,"water"),b=Metric(d,"food");
                    var row=new Dictionary<string,object>{{"id",id},{"portals",p},{"water",w},{"food",b}};
                    foreach(string field in new[]{"daily","destinations"}){
                        var values=Json.Obj(Json.Get(d,field));var clean=new Dictionary<string,object>();
                        foreach(var kv in values){
                            DateTime day;
                            bool valid=field=="daily"?DateTime.TryParseExact(kv.Key,"yyyy-MM-dd",CultureInfo.InvariantCulture,DateTimeStyles.None,out day)&&day>=DateTime.UtcNow.Date.AddDays(-30)&&day<=DateTime.UtcNow.Date:new[]{"og","uc","tb","sw","if","darn"}.Contains(kv.Key);
                            if(valid&&kv.Value is long&&(long)kv.Value>=0&&(long)kv.Value<=p)clean[kv.Key]=kv.Value;
                        }
                        if(clean.Count>0)row[field]=clean;
                    }
                    result.Streams.Add(row);
                    result.Portals+=p;result.Water+=w;result.Food+=b;result.ExportCount++;
                    foreach(object val in Json.Obj(Json.Get(d,"candidates")).Values) {
                        var name=val as string;if(!String.IsNullOrWhiteSpace(name)&&name.Length<=64)result.Candidates.Add(name);
                    }
                } catch(IOException){result.Skipped++;} catch(FormatException){result.Skipped++;}
            }
            return result;
        }
        static long Metric(Dictionary<string,object>d,string key) {
            object obj=Json.Get(d,key);if(!(obj is long))throw new FormatException("Statistik unvollständig.");
            long v=(long)obj;if(v<0||v>100000000)throw new FormatException("Statistik ungültig.");return v;
        }
    }
    sealed class Config {
        static readonly string Folder=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"OnePullPortalSync-MSIX");
        static readonly string FileName=Path.Combine(Folder,"settings.json");
        public string Wow=@"C:\World of Warcraft\_forever_";
        public string Url=PublicRegistration.Root;
        public string Token="";
        public bool ShareStats,AutoSync,AutoUpdate,RegistrationPending;
        public string ConsentUrl="";
        public bool HasConsent { get {return !String.IsNullOrWhiteSpace(Token)&&ConsentUrl!=""&&String.Equals(ConsentUrl,Url.Trim().TrimEnd('/'),StringComparison.Ordinal);}}
        public void GrantConsent(){ConsentUrl=Url.Trim().TrimEnd('/');}
        public void RevokeConsent(){ConsentUrl="";AutoSync=false;ShareStats=false;}
        public bool Tray=true;public string Language="de";
        public static Config Load() {
            var c=new Config();
            try {
                var d=Json.Obj(Json.Serializer().DeserializeObject(File.ReadAllText(FileName)));
                if(Json.Str(d,"wow")!="")c.Wow=Json.Str(d,"wow");
                if(Json.Str(d,"url")!="")c.Url=Json.Str(d,"url");
                string enc=Json.Str(d,"token");
                if(enc!="")c.Token=Encoding.UTF8.GetString(ProtectedData.Unprotect(Convert.FromBase64String(enc),null,DataProtectionScope.CurrentUser));
                c.RegistrationPending=Json.Flag(d,"registrationPending");c.ShareStats=Json.Flag(d,"shareStats");c.AutoSync=Json.Flag(d,"autoSync");c.AutoUpdate=Json.Flag(d,"autoUpdate");c.Tray=!d.ContainsKey("tray")||Json.Flag(d,"tray");c.Language=Lang.Valid(Json.Str(d,"language"));c.ConsentUrl=Json.Str(d,"consentUrl");if(!c.HasConsent)c.RevokeConsent();
            } catch {}
            return c;
        }
        public void Save() {
            Directory.CreateDirectory(Folder);
            string enc=Token==""?"":Convert.ToBase64String(ProtectedData.Protect(Encoding.UTF8.GetBytes(Token),null,DataProtectionScope.CurrentUser));
            Atomic.Write(FileName,Json.Serializer().Serialize(new Dictionary<string,object>{{"wow",Wow},{"url",Url},{"token",enc},{"registrationPending",RegistrationPending},{"consentUrl",ConsentUrl},{"shareStats",ShareStats},{"autoSync",AutoSync},{"autoUpdate",AutoUpdate},{"tray",Tray},{"language",Language}}));
        }
    }
    static class PublicRegistration {
        public const string Root="https://onepullportal.duckdns.org";
        public static Config Create(string wow) {
            var bytes=new byte[32];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(bytes);
            string token="opp_"+Convert.ToBase64String(bytes).TrimEnd('=').Replace('+','-').Replace('/','_');
            return new Config{Wow=wow,Url=Root,Token=token,RegistrationPending=true,AutoSync=false,AutoUpdate=false,ShareStats=false};
        }
        public static bool IsPublic(Config c){return String.Equals(c.Url.TrimEnd('/'),Root,StringComparison.OrdinalIgnoreCase);}
        public static void Register(Config c) {
            if(!c.RegistrationPending||!IsPublic(c)||!Regex.IsMatch(c.Token??"",@"^opp_[A-Za-z0-9_-]{43}$"))
                throw new InvalidOperationException(Lang.T("Registrierung nicht möglich."));
            var d=Api.Call(c,"/v1/sync",new Dictionary<string,object>{{"register",true},{"schema",1}});
            if(!Json.Flag(d,"registered")||Json.Num(d,"schema")!=1||Json.Str(d,"realm")!="forever-eu-pvp")
                throw new InvalidDataException(Lang.T("Registrierung nicht bestätigt."));
        }
    }
    static class Atomic {
        public static void Write(string file,string content) {
            string temp=file+"."+Guid.NewGuid().ToString("N")+".tmp";
            try {File.WriteAllText(temp,content,new UTF8Encoding(false));if(File.Exists(file))File.Replace(temp,file,null);else File.Move(temp,file);}
            finally {if(File.Exists(temp))File.Delete(temp);}
        }
    }
    static class Api {
        public static Uri Endpoint(string root,string path) {
            Uri u;
            if(!Uri.TryCreate(root.TrimEnd('/')+path,UriKind.Absolute,out u)||u.UserInfo!=""||u.Fragment!=""||u.Query!="")throw new InvalidOperationException("Ungültige Serveradresse.");
            if(u.Scheme!=Uri.UriSchemeHttps && !(u.Scheme==Uri.UriSchemeHttp && u.IsLoopback))throw new InvalidOperationException("Zugangscodes nur über HTTPS oder einen lokalen SSH-Tunnel senden.");
            return u;
        }
        public static Dictionary<string,object> Call(Config cfg,string path,object body=null) {
            if(!cfg.HasConsent)throw new InvalidOperationException(Lang.T("Community erst ausdrücklich verbinden."));
            ServicePointManager.SecurityProtocol=(SecurityProtocolType)3072;
            var req=(HttpWebRequest)WebRequest.Create(Endpoint(cfg.Url,path));
            req.AllowAutoRedirect=false;req.Timeout=15000;req.ReadWriteTimeout=15000;req.Headers[HttpRequestHeader.Authorization]="Bearer "+cfg.Token.Trim();
            req.Method=body==null?"GET":"POST";req.Accept="application/json";
            if(body!=null) {
                byte[] bytes=Encoding.UTF8.GetBytes(Json.Serializer().Serialize(body));req.ContentType="application/json";req.ContentLength=bytes.Length;
                using(var stream=req.GetRequestStream())stream.Write(bytes,0,bytes.Length);
            }
            try {
                using(var resp=(HttpWebResponse)req.GetResponse()) {
                    if((int)resp.StatusCode!=200)throw new InvalidOperationException("Serverantwort "+(int)resp.StatusCode);
                    using(var rd=new StreamReader(resp.GetResponseStream(),Encoding.UTF8)){string text=rd.ReadToEnd();if(text.Length>4000000)throw new InvalidOperationException("Antwort zu groß.");return Json.Obj(Json.Serializer().DeserializeObject(text));}
                }
            } catch(WebException ex) {
                if(ex.Response!=null) {
                    using(var resp=ex.Response)using(var rd=new StreamReader(resp.GetResponseStream())) {
                        try {string error=Json.Str(Json.Obj(Json.Serializer().DeserializeObject(rd.ReadToEnd())),"error");if(error!="")throw new InvalidOperationException(error);}catch(ArgumentException){}
                    }
                }
                throw new InvalidOperationException("Sync-Server nicht erreichbar. Verbindung oder SSH-Tunnel prüfen.");
            }
        }
        public static string LuaQuote(string text) {
            var s=new StringBuilder("\"");
            foreach(char c in text) {
                if(c=='"'||c=='\\')s.Append('\\').Append(c);
                else if(c<32||c==127)s.Append('\\').Append(((int)c).ToString("000",CultureInfo.InvariantCulture));
                else s.Append(c);
            }
            return s.Append('"').ToString();
        }
        public static void WriteSnapshot(Config cfg,Dictionary<string,object>d) {
            if(Json.Num(d,"schema")!=1||Json.Str(d,"realm")!="forever-eu-pvp")throw new InvalidOperationException("Server liefert eine unbekannte Sync-Version.");
            long now=Json.Num(d,"now");if(now<1)throw new InvalidOperationException("Serverzeit fehlt.");
            string folder=Path.Combine(cfg.Wow,"Interface","AddOns","OnePullPortal");
            string file=Path.Combine(folder,"CommunitySnapshot.lua");
            if(!File.Exists(Path.Combine(folder,"OnePullPortal.toc"))||!File.Exists(file))throw new InvalidOperationException("Addon 0.4 benötigt. WoW-Ordner prüfen.");
            var s=new StringBuilder("-- Automatisch erzeugter Community-Snapshot.\nlocal _, P = ...\nP.communitySnapshot={schema=1,realm=\"forever-eu-pvp\",updated=");
            s.Append(now.ToString(CultureInfo.InvariantCulture)).Append(",entries={\n");
            foreach(object val in Json.Arr(Json.Get(d,"entries")).Take(5000)) {
                var e=Json.Obj(val);string name=Json.Str(e,"name"),cat=Json.Str(e,"category");long exp=Json.Num(e,"expires");
                if(name.Length<2||name.Length>64||!MainForm.Categories.ContainsKey(cat)||exp<=now)continue;
                s.Append("{name=").Append(LuaQuote(name)).Append(",category=").Append(LuaQuote(cat)).Append(",expires=").Append(exp.ToString(CultureInfo.InvariantCulture)).Append("},\n");
            }
            s.Append("}}\n");Atomic.Write(file,s.ToString());
        }
    }
    static class ClientStatus {
        public static readonly int Interval=10000;
        public static void Write(Config cfg,string state) {
            if(state!="connected"&&state!="offline"&&state!="closed")throw new ArgumentException("Ungültiger Status");
            string file=Path.Combine(cfg.Wow,"Interface","AddOns","OnePullPortal","ClientStatus.lua");
            if(!File.Exists(file))return; // Old addon still supported.
            long now=(long)(DateTime.UtcNow-new DateTime(1970,1,1,0,0,0,DateTimeKind.Utc)).TotalSeconds;
            Atomic.Write(file,"-- Lokaler Status; nur beim UI-Laden gelesen.\nlocal _, P = ...\nP.clientStatus={schema=1,state="+Api.LuaQuote(state)+",checked="+now.ToString(CultureInfo.InvariantCulture)+"}\n");
        }
    }
    sealed class SyncResult {
        public LocalData Local;
        public Dictionary<string,object> Dashboard,Review;
    }
    // Native controls with an intentionally flat, dark visual system.
    sealed class ToggleSwitch : CheckBox {
        static readonly Color Ink=Color.FromArgb(225,234,244), Muted=Color.FromArgb(143,163,184);
        public ToggleSwitch(){SetStyle(ControlStyles.UserPaint|ControlStyles.OptimizedDoubleBuffer|ControlStyles.AllPaintingInWmPaint,true);AutoSize=false;Cursor=Cursors.Hand;Height=36;Width=174;}
        protected override void OnCheckedChanged(EventArgs e){base.OnCheckedChanged(e);Invalidate();}
        protected override void OnPaint(PaintEventArgs e){
            e.Graphics.SmoothingMode=System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            e.Graphics.Clear(BackColor);
            Color track=Checked?Color.FromArgb(36,111,91):Color.FromArgb(53,66,85);
            using(var b=new SolidBrush(track)){e.Graphics.FillRectangle(b,7,10,20,16);e.Graphics.FillEllipse(b,1,10,16,16);e.Graphics.FillEllipse(b,19,10,16,16);}
            using(var b=new SolidBrush(Checked?Color.FromArgb(125,245,206):Muted))e.Graphics.FillEllipse(b,Checked?20:4,13,10,10);
            TextRenderer.DrawText(e.Graphics,Text,Font,new Rectangle(43,0,Math.Max(1,Width-43),Height),Ink,TextFormatFlags.VerticalCenter|TextFormatFlags.Left|TextFormatFlags.EndEllipsis);
            if(Focused&&ShowFocusCues)ControlPaint.DrawFocusRectangle(e.Graphics,ClientRectangle);
        }
    }
    sealed class GridSurface : Panel {
        readonly DataGridView grid;
        readonly string emptyTitle,emptyDescription;
        public GridSurface(DataGridView view,string title,string description) {
            grid=view;emptyTitle=title;emptyDescription=description;
            Dock=DockStyle.Fill;Margin=new Padding(0);BackColor=Color.FromArgb(22,31,45);Controls.Add(grid);
            grid.Paint+=PaintEmpty;grid.RowsAdded+=(o,e)=>grid.Invalidate();grid.RowsRemoved+=(o,e)=>grid.Invalidate();grid.Resize+=(o,e)=>grid.Invalidate();
        }
        void PaintEmpty(object sender,PaintEventArgs e){
            if(grid.Rows.Count!=0)return;
            int h=Math.Max(0,grid.ClientSize.Height-grid.ColumnHeadersHeight);
            if(h<25)return;
            int y=grid.ColumnHeadersHeight+Math.Max(4,(h-61)/2),w=Math.Max(10,grid.ClientSize.Width-24);
            using(var titleFont=new Font("Segoe UI Semibold",12))using(var detailFont=new Font("Segoe UI",10)){
                TextRenderer.DrawText(e.Graphics,Lang.T(emptyTitle),titleFont,new Rectangle(12,y,w,27),Color.FromArgb(223,233,245),TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);
                if(h>=61)TextRenderer.DrawText(e.Graphics,Lang.T(emptyDescription),detailFont,new Rectangle(12,y+30,w,28),Color.FromArgb(147,165,185),TextFormatFlags.HorizontalCenter|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);
            }
        }
    }
    sealed class MainForm : Form {
        public static readonly Dictionary<string,string> Categories=new Dictionary<string,string>{{"unpaid","Nicht bezahlt"},{"trade","Handelsproblem"},{"abuse","Belästigung"},{"other","Sonstiges"}};
        static readonly Color Bg=Color.FromArgb(12,18,28), Sidebar=Color.FromArgb(16,23,35), PanelColor=Color.FromArgb(22,31,45), Raised=Color.FromArgb(26,38,53), Line=Color.FromArgb(40,54,71), TextColor=Color.FromArgb(235,241,249), Muted=Color.FromArgb(147,165,185), Accent=Color.FromArgb(108,231,191), Gold=Color.FromArgb(250,198,105), Purple=Color.FromArgb(185,173,255);
        readonly TextBox url=new TextBox(),token=new TextBox(),wow=new TextBox(),search=new TextBox();
        readonly ToggleSwitch share=new ToggleSwitch(),auto=new ToggleSwitch(),trayToggle=new ToggleSwitch(),updateToggle=new ToggleSwitch();
        readonly ComboBox language=new ComboBox();
        readonly TextBox reportNote=new TextBox(),appealName=new TextBox(),appealNote=new TextBox();
        readonly DataGridView rankingGrid=new DataGridView(),daysGrid=new DataGridView(),citiesGrid=new DataGridView(),myAppeals=new DataGridView(),appealsGrid=new DataGridView(),auditGrid=new DataGridView();
        readonly Label rankingState=new Label(),statToday=new Label(),statWeek=new Label(),statActive=new Label(),statAll=new Label();
        readonly Button rankingButton=new Button(),setupButton=new Button(),webCodeButton=new Button(),disconnectButton=new Button(),caseDetailsButton=new Button(),appealButton=new Button(),acceptAppeal=new Button(),rejectAppeal=new Button(),updateButton=new Button();
        NotifyIcon trayIcon;DateTime nextUpdate=DateTime.UtcNow.AddSeconds(25),nextRegistration=DateTime.MinValue;bool updating;
        readonly ComboBox candidate=new ComboBox(),category=new ComboBox();
        readonly Label status=new Label(),localStatus=new Label(),statPortals=new Label(),statEntries=new Label(),statUsers=new Label(),statWater=new Label();
        readonly Label pageTitle=new Label(),pageSubtitle=new Label(),connection=new Label(),navVersion=new Label(),updateInfo=new Label();
        readonly DataGridView entries=new DataGridView(),mine=new DataGridView(),pending=new DataGridView(),approved=new DataGridView();
        readonly Panel content=new Panel();
        readonly Dictionary<string,Panel> pages=new Dictionary<string,Panel>();
        readonly Dictionary<string,Button> navButtons=new Dictionary<string,Button>();
        readonly Dictionary<string,string> titles=new Dictionary<string,string>{{"Blacklist","Community-Blacklist"},{"Meldungen","Meldungen"},{"Prüfung","Moderation"},{"Einstellungen","Einstellungen"},{"Community","Community-Dashboard"},{"Rangliste","Rangliste"},{"Einspruch","Einspruch / Prüfbitte"},{"Verlauf","Prüfverlauf"},{"Programm","Programm"}};
        readonly Dictionary<string,string> subtitles=new Dictionary<string,string>{{"Blacklist","Geprüfte Einträge und gemeinsame Portal-Statistik"},{"Meldungen","Charaktere melden und den Prüfstatus verfolgen"},{"Prüfung","Offene Meldungen prüfen und Freigaben verwalten"},{"Einstellungen","Verbindung, Spielordner und Datenschutz"},{"Community","Gemeinsame Statistiken seit Version 0.5"},{"Rangliste","Freiwilliger Portalvergleich unter zufälligen Aliasnamen"},{"Einspruch","Eine aktive Sperre erneut prüfen lassen"},{"Verlauf","Einsprüche und Entscheidungen der Moderation"},{"Programm","Sprache, Hintergrundmodus und Updates"}};
        string currentPage="Blacklist";
        readonly Button syncButton=new Button(),sendButton=new Button(),approveButton=new Button(),rejectButton=new Button(),revokeButton=new Button();
        readonly System.Windows.Forms.Timer timer=new System.Windows.Forms.Timer();
        readonly ToolTip hint=new ToolTip();
        Dictionary<string,object> last=new Dictionary<string,object>();bool busy,closing;
        Config cfg;
        readonly bool previewMode;
        public MainForm(bool preview=false,string previewLanguage="de") {
            previewMode=preview;
            cfg=preview?new Config{Language=previewLanguage}:Config.Load();Lang.Code=cfg.Language;
            Text="One Pull Portal Sync";AutoScaleMode=AutoScaleMode.None;ClientSize=new Size(1110,700);MinimumSize=new Size(900,620);StartPosition=FormStartPosition.CenterScreen;
            BackColor=Bg;ForeColor=TextColor;Font=new Font("Segoe UI",10);
            SetStyle(ControlStyles.OptimizedDoubleBuffer,true);
            var root=MakeLayout(2,1,Bg);root.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,206));root.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));root.RowStyles.Add(new RowStyle(SizeType.Percent,100));Controls.Add(root);
            root.Controls.Add(BuildSidebar(),0,0);
            var main=MakeLayout(1,3,Bg);main.Padding=new Padding(24,18,24,12);main.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));
            main.RowStyles.Add(new RowStyle(SizeType.Absolute,83));main.RowStyles.Add(new RowStyle(SizeType.Percent,100));main.RowStyles.Add(new RowStyle(SizeType.Absolute,60));
            root.Controls.Add(main,1,0);
            var header=MakeLayout(2,1,Bg);header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));header.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,174));header.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            var headings=MakeLayout(1,2,Bg);headings.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));headings.RowStyles.Add(new RowStyle(SizeType.Absolute,42));headings.RowStyles.Add(new RowStyle(SizeType.Absolute,26));
            SetupLabel(pageTitle,"Community-Blacklist",25,TextColor,true);SetupLabel(pageSubtitle,"",10,Muted);headings.Controls.Add(pageTitle,0,0);headings.Controls.Add(pageSubtitle,0,1);header.Controls.Add(headings,0,0);
            StyleButton(syncButton,"Synchronisieren",true);syncButton.Dock=DockStyle.Fill;syncButton.Margin=new Padding(6,7,0,32);header.Controls.Add(syncButton,1,0);main.Controls.Add(header,0,0);
            content.Dock=DockStyle.Fill;content.Margin=new Padding(0);content.BackColor=Bg;main.Controls.Add(content,0,1);
            pages["Community"]=BuildCommunity();pages["Rangliste"]=BuildRanking();pages["Einspruch"]=BuildAppeals();pages["Verlauf"]=BuildAudit();pages["Programm"]=BuildProgram();pages["Blacklist"]=BuildOverview();pages["Meldungen"]=BuildReports();pages["Einstellungen"]=BuildSettings();pages["Prüfung"]=BuildAdmin();
            foreach(var p in pages.Values){p.Visible=false;content.Controls.Add(p);}
            var footer=MakeLayout(1,2,Bg);footer.Padding=new Padding(0,8,0,0);footer.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));footer.RowStyles.Add(new RowStyle(SizeType.Absolute,24));footer.RowStyles.Add(new RowStyle(SizeType.Absolute,24));
            SetupLabel(localStatus,"Lokal: noch nicht gelesen",10,Muted);SetupLabel(status,"Nicht verbunden – Community unter Einstellungen verbinden.",10,Muted);
            localStatus.AutoEllipsis=status.AutoEllipsis=true;status.TextChanged+=(o,e)=>hint.SetToolTip(status,status.Text);localStatus.TextChanged+=(o,e)=>hint.SetToolTip(localStatus,localStatus.Text);
            footer.Controls.Add(localStatus,0,0);footer.Controls.Add(status,0,1);main.Controls.Add(footer,0,2);
            url.Text=preview?"https://sync.example.invalid":cfg.Url;token.Text=preview?"":cfg.Token;wow.Text=preview?@"C:\World of Warcraft\_forever_":cfg.Wow;
            share.Checked=cfg.ShareStats;auto.Checked=cfg.AutoSync;
            Navigate("Community");SetAdminVisible(false);SetConnection(false);
            syncButton.Click+=async (o,e)=>await SyncNow();
            share.CheckedChanged+=async(o,e)=>{if(!preview){SaveUiConfig();if(!share.Checked&&!busy&&cfg.HasConsent)await SyncNow(false);}};auto.CheckedChanged+=(o,e)=>{if(!preview)SaveUiConfig();};
            if(!preview) {
                timer.Interval=ClientStatus.Interval;timer.Tick+=async(o,e)=>{
                    if(cfg.HasConsent&&cfg.AutoSync&&!busy&&!closing)await SyncNow(false);
                    if(cfg.AutoUpdate&&!busy&&!closing&&!updating&&DateTime.UtcNow>=nextUpdate){nextUpdate=DateTime.UtcNow.AddMinutes(5);await CheckAddon(true);}
                };timer.Start();
                trayIcon=new NotifyIcon{Icon=SystemIcons.Application,Text="One Pull Portal Sync",Visible=false};
                var menu=new ContextMenuStrip();menu.Items.Add(Lang.T("Öffnen"),null,(o,e)=>RestoreWindow());menu.Items.Add(Lang.T("Synchronisieren"),null,async(o,e)=>await SyncNow(false));menu.Items.Add(Lang.T("Beenden"),null,(o,e)=>Close());trayIcon.ContextMenuStrip=menu;trayIcon.DoubleClick+=(o,e)=>RestoreWindow();
                Resize+=(o,e)=>{if(cfg.Tray&&WindowState==FormWindowState.Minimized){Hide();trayIcon.Visible=true;}};

                Shown+=async(o,e)=>{if(!cfg.HasConsent)Navigate("Einstellungen");await SyncNow(false);};
            }
            FormClosed+=(o,e)=>{closing=true;timer.Dispose();if(trayIcon!=null){trayIcon.Visible=false;trayIcon.Dispose();}if(!preview)try{ClientStatus.Write(cfg,"closed");}catch{}};
        }
        protected override void OnHandleCreated(EventArgs e){
            base.OnHandleCreated(e);
            try{int dark=1;if(DwmSetWindowAttribute(Handle,20,ref dark,4)!=0)DwmSetWindowAttribute(Handle,19,ref dark,4);}catch{}
        }
        [System.Runtime.InteropServices.DllImport("dwmapi.dll")]static extern int DwmSetWindowAttribute(IntPtr hwnd,int attr,ref int value,int size);
        static TableLayoutPanel MakeLayout(int cols,int rows,Color background){return new TableLayoutPanel{Dock=DockStyle.Fill,ColumnCount=cols,RowCount=rows,Margin=new Padding(0),Padding=new Padding(0),BackColor=background,GrowStyle=TableLayoutPanelGrowStyle.FixedSize};}
        static Panel Page(){return new Panel{Dock=DockStyle.Fill,BackColor=Bg,Margin=new Padding(0)};}
        static void SetupLabel(Label l,string text,float size,Color color,bool semibold=false){
            l.Text=Lang.T(text);l.ForeColor=color;l.Font=new Font(semibold?"Segoe UI Semibold":"Segoe UI",size);l.AutoSize=false;l.Dock=DockStyle.Fill;l.TextAlign=ContentAlignment.MiddleLeft;l.Margin=new Padding(0);
        }
        static Label LabelText(string title,float size,Color color,bool semibold=false){var l=new Label();SetupLabel(l,title,size,color,semibold);return l;}
        static void StyleButton(Button b,string text,bool primary=false){
            b.Text=Lang.T(text);b.FlatStyle=FlatStyle.Flat;b.FlatAppearance.BorderSize=primary?0:1;b.FlatAppearance.BorderColor=Line;
            b.BackColor=primary?Color.FromArgb(29,104,84):Raised;b.ForeColor=primary?Color.FromArgb(224,255,244):TextColor;
            b.FlatAppearance.MouseOverBackColor=primary?Color.FromArgb(36,126,101):Color.FromArgb(36,53,70);b.FlatAppearance.MouseDownBackColor=Color.FromArgb(26,75,64);
            b.Font=new Font("Segoe UI Semibold",10);b.Height=38;b.AutoSize=false;b.Width=150;b.Padding=new Padding(6,0,6,0);b.Cursor=Cursors.Hand;b.Margin=new Padding(0);
        }
        static Panel Surface(){var p=new Panel{Dock=DockStyle.Fill,Margin=new Padding(0),BackColor=PanelColor,Padding=new Padding(15)};p.Paint+=(o,e)=>{using(var pen=new Pen(Line))e.Graphics.DrawRectangle(pen,0,0,Math.Max(0,p.Width-1),Math.Max(0,p.Height-1));};return p;}
        static Panel FieldWrap(TextBox b,bool password=false,string placeholder=""){
            var p=new Panel{Dock=DockStyle.Fill,BackColor=Raised,Margin=new Padding(0),Padding=new Padding(12,8,12,8)};
            b.BackColor=Raised;b.ForeColor=TextColor;b.BorderStyle=BorderStyle.None;b.Font=new Font("Segoe UI",11);b.Dock=DockStyle.None;b.UseSystemPasswordChar=password;
            p.Controls.Add(b);p.Resize+=(o,e)=>b.SetBounds(12,Math.Max(2,(p.Height-b.PreferredHeight)/2),Math.Max(1,p.Width-24),b.PreferredHeight);
            b.SetBounds(12,8,Math.Max(1,p.Width-24),b.PreferredHeight);
            p.Paint+=(o,e)=>{using(var pen=new Pen(b.Focused?Accent:Line))e.Graphics.DrawRectangle(pen,0,0,Math.Max(0,p.Width-1),Math.Max(0,p.Height-1));};
            b.GotFocus+=(o,e)=>p.Invalidate();b.LostFocus+=(o,e)=>p.Invalidate();
            if(placeholder!="")b.HandleCreated+=(o,e)=>{try{SendMessage(b.Handle,0x1501,IntPtr.Zero,Lang.T(placeholder));}catch{}};
            return p;
        }
        [System.Runtime.InteropServices.DllImport("user32.dll",CharSet=System.Runtime.InteropServices.CharSet.Unicode)]static extern IntPtr SendMessage(IntPtr hwnd,uint msg,IntPtr wParam,string lParam);
        static void StyleCombo(ComboBox b,bool editable){
            b.Dock=DockStyle.Fill;b.BackColor=Raised;b.ForeColor=TextColor;b.FlatStyle=FlatStyle.Flat;b.Font=new Font("Segoe UI",11);
            b.DropDownStyle=editable?ComboBoxStyle.DropDown:ComboBoxStyle.DropDownList;b.DrawMode=DrawMode.OwnerDrawFixed;b.ItemHeight=28;
            b.DrawItem+=(o,e)=>{if(e.Index<0)return;bool sel=(e.State&DrawItemState.Selected)!=0;using(var brush=new SolidBrush(sel?Color.FromArgb(35,81,75):Raised))e.Graphics.FillRectangle(brush,e.Bounds);TextRenderer.DrawText(e.Graphics,Convert.ToString(b.Items[e.Index]),b.Font,new Rectangle(e.Bounds.X+8,e.Bounds.Y,e.Bounds.Width-8,e.Bounds.Height),TextColor,TextFormatFlags.Left|TextFormatFlags.VerticalCenter|TextFormatFlags.EndEllipsis);};
        }
        Panel BuildSidebar(){
            var side=new Panel{Dock=DockStyle.Fill,BackColor=Sidebar,Margin=new Padding(0),Padding=new Padding(14,18,14,12)};
            side.Paint+=(o,e)=>{using(var p=new Pen(Line))e.Graphics.DrawLine(p,side.Width-1,0,side.Width-1,side.Height);};
            var layout=MakeLayout(1,3,Sidebar);layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));layout.RowStyles.Add(new RowStyle(SizeType.Absolute,84));layout.RowStyles.Add(new RowStyle(SizeType.Percent,100));layout.RowStyles.Add(new RowStyle(SizeType.Absolute,150));side.Controls.Add(layout);
            var brand=new Panel{Dock=DockStyle.Fill,BackColor=Sidebar,Margin=new Padding(0)};
            var tile=LabelText("OP",15,Accent,true);tile.Dock=DockStyle.None;tile.TextAlign=ContentAlignment.MiddleCenter;tile.BackColor=Color.FromArgb(29,66,62);tile.SetBounds(0,2,43,43);brand.Controls.Add(tile);
            var logo=LabelText("One Pull",17,TextColor,true);logo.Dock=DockStyle.None;logo.SetBounds(53,0,124,27);brand.Controls.Add(logo);
            var brandSub=LabelText("PORTAL SYNC",9,Muted,true);brandSub.Dock=DockStyle.None;brandSub.SetBounds(53,28,124,19);brand.Controls.Add(brandSub);layout.Controls.Add(brand,0,0);
            var nav=new FlowLayoutPanel{Dock=DockStyle.Fill,BackColor=Sidebar,FlowDirection=FlowDirection.TopDown,WrapContents=false,Margin=new Padding(0),Padding=new Padding(0),AutoScroll=true};
            foreach(string k in new[]{"Community","Rangliste","Blacklist","Meldungen","Einspruch","Prüfung","Verlauf","Einstellungen","Programm"}){
                string key=k;var b=new Button();StyleButton(b,k=="Prüfung"?"Moderation":k);b.Width=176;b.Height=43;b.Margin=new Padding(0,0,0,6);b.TextAlign=ContentAlignment.MiddleLeft;b.Padding=new Padding(14,0,6,0);b.FlatAppearance.BorderSize=0;
                b.Click+=(o,e)=>Navigate(key);b.Paint+=(o,e)=>{if(currentPage==key){using(var brush=new SolidBrush(Accent))e.Graphics.FillRectangle(brush,0,7,3,b.Height-14);}};navButtons[k]=b;nav.Controls.Add(b);
            }
            layout.Controls.Add(nav,0,1);
            var bottom=MakeLayout(1,4,Sidebar);bottom.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));bottom.RowStyles.Add(new RowStyle(SizeType.Absolute,36));bottom.RowStyles.Add(new RowStyle(SizeType.Absolute,36));bottom.RowStyles.Add(new RowStyle(SizeType.Absolute,44));bottom.RowStyles.Add(new RowStyle(SizeType.Absolute,25));
            share.Text=Lang.T("Statistik teilen");share.BackColor=Sidebar;share.Dock=DockStyle.Fill;share.Margin=new Padding(0);auto.Text=Lang.T("Auto-Sync (10 s)");auto.BackColor=Sidebar;auto.Dock=DockStyle.Fill;auto.Margin=new Padding(0);
            hint.SetToolTip(share,Lang.T("Nur anonyme Summen übertragen. Standardmäßig aus."));hint.SetToolTip(auto,Lang.T("Alle 10 Sekunden synchronisieren."));
            bottom.Controls.Add(share,0,0);bottom.Controls.Add(auto,0,1);
            SetupLabel(connection,"Offline",10,Muted,true);connection.TextAlign=ContentAlignment.MiddleCenter;connection.BackColor=Raised;connection.Margin=new Padding(0,5,0,5);bottom.Controls.Add(connection,0,2);
            SetupLabel(navVersion,"Version 1.0.4 RC5 Security",9,Muted);navVersion.TextAlign=ContentAlignment.MiddleCenter;bottom.Controls.Add(navVersion,0,3);layout.Controls.Add(bottom,0,2);
            return side;
        }
        void Navigate(string key){
            if(!pages.ContainsKey(key))return;
            if(key=="Prüfung"&&!navButtons[key].Visible&&Visible)return;
            currentPage=key;foreach(var item in pages){item.Value.Visible=item.Key==key;if(item.Key==key)item.Value.BringToFront();}
            foreach(var item in navButtons){bool active=item.Key==key;item.Value.BackColor=active?Color.FromArgb(31,66,66):Sidebar;item.Value.ForeColor=active?Accent:Muted;item.Value.FlatAppearance.MouseOverBackColor=active?Color.FromArgb(35,77,74):Raised;item.Value.Invalidate();}
            pageTitle.Text=Lang.T(titles[key]);pageSubtitle.Text=Lang.T(subtitles[key]);
        }
        void SetAdminVisible(bool enabled){webCodeButton.Visible=!enabled;navButtons["Prüfung"].Visible=enabled;navButtons["Verlauf"].Visible=enabled;if(!enabled&&(currentPage=="Prüfung"||currentPage=="Verlauf"))Navigate("Community");}
        void SetConnection(bool online){connection.Text="●   "+Lang.T(online?"Verbunden":"Offline");connection.ForeColor=online?Accent:Muted;connection.BackColor=online?Color.FromArgb(25,62,54):Raised;}
        static void Card(TableLayoutPanel panel,int index,string title,Label number,Color tint){
            var outer=Surface();outer.Padding=new Padding(13,11,10,9);outer.Margin=new Padding(index==0?0:5,0,index==3?0:5,0);
            var layout=MakeLayout(1,2,PanelColor);layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));layout.RowStyles.Add(new RowStyle(SizeType.Absolute,24));layout.RowStyles.Add(new RowStyle(SizeType.Percent,100));outer.Controls.Add(layout);
            layout.Controls.Add(LabelText(title,10,Muted),0,0);SetupLabel(number,"—",24,tint,true);number.AutoEllipsis=true;layout.Controls.Add(number,0,1);
            outer.Paint+=(o,e)=>{using(var b=new SolidBrush(tint))e.Graphics.FillRectangle(b,0,0,outer.Width,3);};panel.Controls.Add(outer,index,0);
        }
        static void Table(DataGridView view,params string[] headings){
            view.Dock=DockStyle.Fill;view.Margin=new Padding(0);view.BackgroundColor=PanelColor;view.BorderStyle=BorderStyle.None;view.GridColor=Line;view.EnableHeadersVisualStyles=false;
            view.AllowUserToAddRows=false;view.AllowUserToDeleteRows=false;view.AllowUserToResizeRows=false;view.AllowUserToResizeColumns=false;view.RowHeadersVisible=false;view.ReadOnly=true;view.MultiSelect=false;view.SelectionMode=DataGridViewSelectionMode.FullRowSelect;
            view.ColumnHeadersHeight=38;view.ColumnHeadersHeightSizeMode=DataGridViewColumnHeadersHeightSizeMode.DisableResizing;view.RowTemplate.Height=42;view.AutoSizeColumnsMode=DataGridViewAutoSizeColumnsMode.Fill;view.CellBorderStyle=DataGridViewCellBorderStyle.SingleHorizontal;view.ColumnHeadersBorderStyle=DataGridViewHeaderBorderStyle.None;
            var header=new DataGridViewCellStyle{BackColor=Raised,ForeColor=Muted,SelectionBackColor=Raised,SelectionForeColor=Muted,Font=new Font("Segoe UI Semibold",10),Padding=new Padding(10,0,4,0),Alignment=DataGridViewContentAlignment.MiddleLeft};
            view.ColumnHeadersDefaultCellStyle=header;view.DefaultCellStyle=new DataGridViewCellStyle{BackColor=PanelColor,ForeColor=TextColor,SelectionBackColor=Color.FromArgb(31,67,65),SelectionForeColor=Accent,Font=new Font("Segoe UI",11),Padding=new Padding(10,0,4,0),Alignment=DataGridViewContentAlignment.MiddleLeft};
            view.AlternatingRowsDefaultCellStyle.BackColor=Color.FromArgb(23,33,48);
            foreach(string heading in headings){var col=new DataGridViewTextBoxColumn{HeaderText=Lang.T(heading),SortMode=DataGridViewColumnSortMode.NotSortable,FillWeight=heading=="Charakter"?46:27,MinimumWidth=80};view.Columns.Add(col);}
            view.DataError+=(o,e)=>{e.ThrowException=false;};
        }
        static void AddRow(DataGridView table,object tag,params string[] fields){int i=table.Rows.Add(fields.Cast<object>().ToArray());table.Rows[i].Tag=tag;}
        static TableLayoutPanel Section(Panel page,int rows){var g=MakeLayout(1,rows,Bg);g.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));page.Controls.Add(g);return g;}
        Panel BuildOverview(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Absolute,103));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            var cards=MakeLayout(4,1,Bg);for(int i=0;i<4;i++)cards.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,25));cards.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            Card(cards,0,"Portale gesamt",statPortals,Gold);Card(cards,1,"Geprüfte Sperren",statEntries,Accent);Card(cards,2,"Teilnehmer",statUsers,Purple);Card(cards,3,"Wasser / Brot",statWater,Accent);g.Controls.Add(cards,0,0);
            var box=Surface();g.Controls.Add(box,0,2);var l=MakeLayout(1,3,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,44));l.RowStyles.Add(new RowStyle(SizeType.Absolute,10));l.RowStyles.Add(new RowStyle(SizeType.Percent,100));box.Controls.Add(l);
            var head=MakeLayout(2,1,PanelColor);head.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));head.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,242));head.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            head.Controls.Add(LabelText("Freigegebene Charaktere",14,TextColor,true),0,0);var field=FieldWrap(search,false,"Charakter suchen …");field.Margin=new Padding(0,3,0,3);head.Controls.Add(field,1,0);search.TextChanged+=(o,e)=>RenderEntries();l.Controls.Add(head,0,0);
            Table(entries,"Charakter","Grund","Gültig bis");l.Controls.Add(new GridSurface(entries,"Keine Einträge auf der Community-Liste","Freigegebene Meldungen erscheinen hier."),0,2);return p;
        }
        Panel BuildReports(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Absolute,226));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            var top=Surface();var l=MakeLayout(2,6,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,60));l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,40));l.RowStyles.Add(new RowStyle(SizeType.Absolute,30));l.RowStyles.Add(new RowStyle(SizeType.Absolute,26));l.RowStyles.Add(new RowStyle(SizeType.Absolute,38));l.RowStyles.Add(new RowStyle(SizeType.Absolute,22));l.RowStyles.Add(new RowStyle(SizeType.Absolute,40));l.RowStyles.Add(new RowStyle(SizeType.Percent,100));top.Controls.Add(l);
            var title=LabelText("Neue Meldung",15,TextColor,true);l.Controls.Add(title,0,0);l.SetColumnSpan(title,2);
            l.Controls.Add(LabelText("Charaktername",10,Muted),0,1);l.Controls.Add(LabelText("Meldegrund",10,Muted),1,1);
            StyleCombo(candidate,true);candidate.Margin=new Padding(0,0,10,0);l.Controls.Add(candidate,0,2);StyleCombo(category,false);foreach(var v in Categories.Values)category.Items.Add(Lang.T(v));category.SelectedIndex=0;l.Controls.Add(category,1,2);
            StyleButton(sendButton,"Zur Prüfung senden",true);sendButton.Width=180;sendButton.Anchor=AnchorStyles.Right|AnchorStyles.Bottom;l.Controls.Add(sendButton,1,5);sendButton.Click+=async(o,e)=>await ReportNow();
            var noteLabel=LabelText("Begründung (optional, nur Moderation)",10,Muted);l.Controls.Add(noteLabel,0,3);l.SetColumnSpan(noteLabel,2);
            reportNote.MaxLength=240;var nf=FieldWrap(reportNote);l.Controls.Add(nf,0,4);l.SetColumnSpan(nf,2);
            l.Controls.Add(LabelText("Keine privaten Daten oder Chatprotokolle.",9,Muted),0,5);g.Controls.Add(top,0,0);
            var box=Surface();var body=MakeLayout(1,2,PanelColor);body.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));body.RowStyles.Add(new RowStyle(SizeType.Absolute,38));body.RowStyles.Add(new RowStyle(SizeType.Percent,100));box.Controls.Add(body);body.Controls.Add(LabelText("Meine Meldungen",14,TextColor,true),0,0);Table(mine,"Charakter","Grund","Status");body.Controls.Add(new GridSurface(mine,"Noch keine eigenen Meldungen","Deine Meldungen und deren Prüfstatus erscheinen hier."),0,1);g.Controls.Add(box,0,2);return p;
        }
        Panel BuildSettings(){
            var p=Page();var g=Section(p,1);g.RowStyles.Add(new RowStyle(SizeType.Percent,100));var box=Surface();g.Controls.Add(box,0,0);var l=MakeLayout(2,12,PanelColor);
            l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));l.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,144));
            foreach(int h in new[]{37,24,40,16,24,40,16,24,40,48,42,42})l.RowStyles.Add(new RowStyle(SizeType.Absolute,h));box.Controls.Add(l);
            var title=LabelText("Verbindung",15,TextColor,true);l.Controls.Add(title,0,0);l.SetColumnSpan(title,2);
            var lab=LabelText("Serveradresse (öffentlich nur HTTPS)",10,Muted);l.Controls.Add(lab,0,1);l.SetColumnSpan(lab,2);var f=FieldWrap(url);l.Controls.Add(f,0,2);l.SetColumnSpan(f,2);
            lab=LabelText("Persönlicher Zugangscode",10,Muted);l.Controls.Add(lab,0,4);l.SetColumnSpan(lab,2);f=FieldWrap(token,true);l.Controls.Add(f,0,5);l.SetColumnSpan(f,2);
            lab=LabelText("WoW Forever Ordner",10,Muted);l.Controls.Add(lab,0,7);l.SetColumnSpan(lab,2);f=FieldWrap(wow);f.Margin=new Padding(0,0,10,0);l.Controls.Add(f,0,8);
            var pick=new Button();StyleButton(pick,"Ordner wählen");pick.Dock=DockStyle.Fill;pick.Click+=(o,e)=>{using(var dialog=new FolderBrowserDialog{SelectedPath=wow.Text})if(dialog.ShowDialog()==DialogResult.OK)wow.Text=dialog.SelectedPath;};l.Controls.Add(pick,1,8);
            var save=new Button();StyleButton(save,"Speichern & verbinden",true);save.Width=205;save.Anchor=AnchorStyles.Right|AnchorStyles.Bottom;save.Click+=async(o,e)=>await ConnectCommunity();l.Controls.Add(save,0,9);l.SetColumnSpan(save,2);
            StyleButton(setupButton,"Community verbinden",true);setupButton.Dock=DockStyle.Fill;setupButton.Margin=new Padding(0,0,8,0);setupButton.Click+=async(o,e)=>await ConnectCommunity();l.Controls.Add(setupButton,0,10);
            StyleButton(webCodeButton,"Web-Code kopieren");webCodeButton.Dock=DockStyle.Fill;webCodeButton.Click+=(o,e)=>CopyWebCode();l.Controls.Add(webCodeButton,1,10);
            StyleButton(disconnectButton,"Community trennen");disconnectButton.Dock=DockStyle.Fill;disconnectButton.Click+=(o,e)=>DisconnectCommunity();l.Controls.Add(disconnectButton,0,11);
            var privacy=new Button();StyleButton(privacy,"Datenschutz");privacy.Dock=DockStyle.Fill;privacy.Click+=(o,e)=>MessageBox.Show(PrivacyNotice(cfg.Url),Lang.T("Datenschutz"),MessageBoxButtons.OK,MessageBoxIcon.Information);l.Controls.Add(privacy,1,11);
            // Connection consent is separate from sharing statistics and addon updates.
            return p;
        }
        Panel BuildRanking(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Absolute,142));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            var top=Surface();g.Controls.Add(top,0,0);var l=MakeLayout(2,3,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));l.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,183));
            l.RowStyles.Add(new RowStyle(SizeType.Absolute,34));l.RowStyles.Add(new RowStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,32));top.Controls.Add(l);
            SetupLabel(rankingState,"Nicht angemeldet",15,TextColor,true);l.Controls.Add(rankingState,0,0);l.SetColumnSpan(rankingState,2);
            var note=LabelText("Nur freiwillig: zufälliger Alias und selbst gemeldete Portalzahlen. Keine Namen oder Goldbeträge.",10,Muted);l.Controls.Add(note,0,1);l.SetColumnSpan(note,2);
            StyleButton(rankingButton,"Teilnehmen",true);rankingButton.Dock=DockStyle.Fill;rankingButton.Click+=async(o,e)=>await ChangeRanking();l.Controls.Add(rankingButton,1,2);
            var box=Surface();g.Controls.Add(box,0,2);var body=MakeLayout(1,2,PanelColor);body.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));body.RowStyles.Add(new RowStyle(SizeType.Absolute,38));body.RowStyles.Add(new RowStyle(SizeType.Percent,100));box.Controls.Add(body);
            body.Controls.Add(LabelText("Top 25 · letzte 7 UTC-Tage",14,TextColor,true),0,0);Table(rankingGrid,"Rang","Alias","7 Tage","Gesamt");body.Controls.Add(new GridSurface(rankingGrid,"Keine Teilnehmer","Die Teilnahme ist freiwillig."),0,1);return p;
        }
        async Task ChangeRanking(){
            if(busy||closing)return;
            var state=Json.Obj(Json.Get(last,"ranking"));bool joining=!Json.Flag(state,"enabled");
            if(!last.ContainsKey("ranking")){status.Text=Lang.T("Rangliste noch nicht verfügbar.");return;}
            if(joining&&!share.Checked){status.Text=Lang.T("Zuerst Statistik teilen aktivieren.");return;}
            if(joining&&MessageBox.Show(Lang.T("Deine bereits geteilten Portalzahlen werden unter einem zufälligen Alias sichtbar. Teilnehmen?"),"One Pull Portal Sync",MessageBoxButtons.YesNo,MessageBoxIcon.Question)!=DialogResult.Yes)return;
            var c=ReadConfig();Busy(true);
            try{var d=await Task.Run(()=>Api.Call(c,"/v1/ranking",new Dictionary<string,object>{{"enabled",joining}}));if(!closing){last=d;DisplayRanking(d);status.Text=Lang.T(joining?"Teilnahme bestätigt.":"Teilnahme beendet.");}}
            catch(Exception ex){if(!closing)status.Text=ex.Message;}finally{if(!closing)Busy(false);}
        }
        void DisplayRanking(Dictionary<string,object>d){
            var v=Json.Obj(Json.Get(d,"ranking"));var own=Json.Obj(Json.Get(v,"self"));bool enabled=Json.Flag(v,"enabled");
            rankingState.Text=enabled?Json.Str(own,"alias")+" · "+Lang.T("Rang")+" "+Json.Num(own,"rank")+" · "+Json.Num(own,"week")+" "+Lang.T("Portale"):Lang.T("Nicht angemeldet");
            rankingButton.Text=Lang.T(enabled?"Teilnahme beenden":"Teilnehmen");
            if(UpdateGrid(rankingGrid,Json.Get(v,"entries")))foreach(var obj in Json.Arr(Json.Get(v,"entries"))){var row=Json.Obj(obj);AddRow(rankingGrid,row,Json.Num(row,"rank").ToString(),Json.Str(row,"alias"),Json.Num(row,"week").ToString("N0"),Json.Num(row,"total").ToString("N0"));}
        }
        static string PrivacyNotice(string destination){
            return Lang.T("Die Community-Verbindung ist freiwillig. Ohne Zustimmung sendet der Client keine Community-Daten.")+"\n\n"+
                Lang.T("Bei Verbindung erhält der Server deinen Zugangscode und einen Verbindungszeitpunkt. Statistik, Rangliste und Meldungen bleiben separat freiwillig.")+"\n\n"+
                Lang.T("Meldungen können Charakternamen, Gründe und freiwillige Notizen enthalten. Geprüfte Sperren werden geteilt. Kundendaten und Goldbeträge bleiben lokal.")+"\n\n"+
                Lang.T("Trennen stoppt weitere Community-Anfragen. Bereits übermittelte Daten werden dadurch nicht serverseitig gelöscht.")+"\n\n"+
                Lang.T("Server: ")+destination+"\nhttps://onepullportal.duckdns.org/#datenschutz";
        }
        async Task ConnectCommunity(){
            if(busy||closing||previewMode)return;
            if(!SaveUiConfig())return;
            if(cfg.HasConsent){await SyncNow(false);return;}
            try{
                bool fresh=String.IsNullOrWhiteSpace(cfg.Token);
                string destination=fresh?PublicRegistration.Root:cfg.Url;
                Api.Endpoint(destination,"/v1/dashboard");
                if(MessageBox.Show(PrivacyNotice(destination)+"\n\n"+Lang.T("Möchtest du die Community jetzt verbinden?"),
                    Lang.T("Community verbinden"),MessageBoxButtons.YesNo,MessageBoxIcon.Question,MessageBoxDefaultButton.Button2)!=DialogResult.Yes)return;
                if(fresh){
                    var c=PublicRegistration.Create(Updater.ValidateGameFolder(wow.Text));
                    c.Language=cfg.Language;c.Tray=cfg.Tray;c.AutoUpdate=cfg.AutoUpdate;
                    cfg=c;url.Text=c.Url;token.Text=c.Token;
                }
                auto.Checked=false;share.Checked=false;cfg.AutoSync=false;cfg.ShareStats=false;
                cfg.GrantConsent();
                // Only enable optional telemetry and periodic synchronization through their own switches.
                cfg.Save();
                nextRegistration=DateTime.MinValue;
                await SyncNow(false);
            }catch(Exception ex){cfg.RevokeConsent();if(!closing)status.Text=ex.Message;}
        }
        void DisconnectCommunity(){
            if(busy||closing||previewMode)return;
            cfg.RevokeConsent();auto.Checked=false;share.Checked=false;
            try{cfg.Save();SetConnection(false);SetAdminVisible(false);last=new Dictionary<string,object>();ClientStatus.Write(cfg,"offline");
                status.Text=Lang.T("Community getrennt. Zugangscode bleibt lokal gespeichert.");}
            catch(Exception ex){status.Text=Lang.T("Trennen nicht gespeichert. Programm schließen und Einstellungen prüfen.")+" "+ex.Message;}
        }
        void CopyWebCode(){
            if(busy||closing||!cfg.HasConsent||Json.Flag(last,"admin")||cfg.RegistrationPending||!PublicRegistration.IsPublic(cfg)||String.IsNullOrWhiteSpace(cfg.Token))return;
            if(MessageBox.Show(Lang.T("Nur für deine eigene Web-Anmeldung. Diesen Code nicht weitergeben."),Lang.T("Web-Code kopieren"),MessageBoxButtons.OKCancel)!=DialogResult.OK)return;
            try{Clipboard.SetText(cfg.Token);status.Text=Lang.T("Kopiert");}catch{status.Text=Lang.T("Zwischenablage nicht verfügbar.");}
        }
        Panel BuildAdmin(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Percent,52));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,48));
            var top=Surface();var l=MakeLayout(1,3,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,36));l.RowStyles.Add(new RowStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,46));top.Controls.Add(l);
            l.Controls.Add(LabelText("Offene Meldungen",14,TextColor,true),0,0);Table(pending,"Charakter","Grund","Zugänge","Begründungen");l.Controls.Add(new GridSurface(pending,"Keine offenen Meldungen","Neue Meldungen werden zur Prüfung vorgelegt."),0,1);
            var buttons=new FlowLayoutPanel{Dock=DockStyle.Fill,Margin=new Padding(0),Padding=new Padding(0,7,0,0),FlowDirection=FlowDirection.RightToLeft,WrapContents=false};StyleButton(approveButton,"Freigeben",true);StyleButton(rejectButton,"Ablehnen");approveButton.Width=110;rejectButton.Width=110;rejectButton.Margin=new Padding(0,0,8,0);buttons.Controls.Add(approveButton);buttons.Controls.Add(rejectButton);StyleButton(caseDetailsButton,"Details");caseDetailsButton.Width=94;caseDetailsButton.Click+=(o,e)=>ShowCase();buttons.Controls.Add(caseDetailsButton);pending.CellDoubleClick+=(o,e)=>ShowCase();l.Controls.Add(buttons,0,2);g.Controls.Add(top,0,0);
            var lower=Surface();var b=MakeLayout(1,3,PanelColor);b.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));b.RowStyles.Add(new RowStyle(SizeType.Absolute,36));b.RowStyles.Add(new RowStyle(SizeType.Percent,100));b.RowStyles.Add(new RowStyle(SizeType.Absolute,46));lower.Controls.Add(b);b.Controls.Add(LabelText("Aktive Freigaben",14,TextColor,true),0,0);Table(approved,"Charakter","Grund","Gültig bis");b.Controls.Add(new GridSurface(approved,"Keine aktiven Freigaben","Freigaben können jederzeit zurückgenommen werden."),0,1);StyleButton(revokeButton,"Freigabe zurücknehmen");revokeButton.Width=190;revokeButton.Anchor=AnchorStyles.Right|AnchorStyles.Bottom;b.Controls.Add(revokeButton,0,2);g.Controls.Add(lower,0,2);
            approveButton.Click+=async(o,e)=>await ReviewNow("approve");rejectButton.Click+=async(o,e)=>await ReviewNow("reject_group");revokeButton.Click+=async(o,e)=>await ReviewNow("revoke");return p;
        }
        Panel BuildCommunity(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Absolute,103));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            var cards=MakeLayout(4,1,Bg);for(int i=0;i<4;i++)cards.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,25));cards.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            Card(cards,0,"Portale heute (UTC)",statToday,Gold);Card(cards,1,"Letzte 7 Tage",statWeek,Accent);Card(cards,2,"Portale gesamt",statAll,Purple);Card(cards,3,"Aktive Clients (24 h)",statActive,Accent);g.Controls.Add(cards,0,0);
            var pair=MakeLayout(2,1,Bg);pair.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,50));pair.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,50));pair.RowStyles.Add(new RowStyle(SizeType.Percent,100));g.Controls.Add(pair,0,2);
            foreach(var item in new[]{new{Grid=daysGrid,Title="Portale pro Tag (UTC)",First="Datum",Index=0},new{Grid=citiesGrid,Title="Beliebteste Reiseziele",First="Stadt",Index=1}}){
                var box=Surface();box.Margin=new Padding(item.Index==1?7:0,0,item.Index==0?7:0,0);pair.Controls.Add(box,item.Index,0);
                var l=MakeLayout(1,2,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,38));l.RowStyles.Add(new RowStyle(SizeType.Percent,100));box.Controls.Add(l);
                l.Controls.Add(LabelText(item.Title,14,TextColor,true),0,0);Table(item.Grid,item.First,"Portale");l.Controls.Add(new GridSurface(item.Grid,"Noch keine Detailstatistik","Neue Daten ab Version 0.5."),0,1);
            }return p;
        }
        Panel BuildAppeals(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Absolute,242));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,100));
            var box=Surface();var l=MakeLayout(1,6,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));foreach(int h in new[]{30,24,36,24,36,40})l.RowStyles.Add(new RowStyle(SizeType.Absolute,h));box.Controls.Add(l);g.Controls.Add(box,0,0);
            l.Controls.Add(LabelText("Prüfbitte einreichen",14,TextColor,true),0,0);l.Controls.Add(LabelText("Charaktername",10,Muted),0,1);appealName.MaxLength=64;l.Controls.Add(FieldWrap(appealName),0,2);
            l.Controls.Add(LabelText("Begründung (nur Moderation)",10,Muted),0,3);appealNote.MaxLength=240;l.Controls.Add(FieldWrap(appealNote),0,4);
            var bottom=MakeLayout(2,1,PanelColor);bottom.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));bottom.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute,185));
            bottom.Controls.Add(LabelText("Keine Identitätsprüfung; jede Prüfbitte wird manuell geprüft.",9,Muted),0,0);StyleButton(appealButton,"Zur Prüfung senden",true);appealButton.Dock=DockStyle.Fill;bottom.Controls.Add(appealButton,1,0);l.Controls.Add(bottom,0,5);
            appealButton.Click+=async(o,e)=>await SubmitAppeal();
            var lower=Surface();var b=MakeLayout(1,2,PanelColor);b.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));b.RowStyles.Add(new RowStyle(SizeType.Absolute,38));b.RowStyles.Add(new RowStyle(SizeType.Percent,100));lower.Controls.Add(b);b.Controls.Add(LabelText("Meine Prüfbitten",14,TextColor,true),0,0);Table(myAppeals,"Charakter","Status","Datum");b.Controls.Add(new GridSurface(myAppeals,"Keine Prüfbitten","Deine Prüfbitten erscheinen hier."),0,1);g.Controls.Add(lower,0,2);return p;
        }
        Panel BuildAudit(){
            var p=Page();var g=Section(p,3);g.RowStyles.Add(new RowStyle(SizeType.Percent,50));g.RowStyles.Add(new RowStyle(SizeType.Absolute,14));g.RowStyles.Add(new RowStyle(SizeType.Percent,50));
            var top=Surface();var l=MakeLayout(1,3,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,36));l.RowStyles.Add(new RowStyle(SizeType.Percent,100));l.RowStyles.Add(new RowStyle(SizeType.Absolute,42));top.Controls.Add(l);g.Controls.Add(top,0,0);
            l.Controls.Add(LabelText("Offene Prüfbitten",14,TextColor,true),0,0);Table(appealsGrid,"Charakter","Begründung","Datum");l.Controls.Add(new GridSurface(appealsGrid,"Keine Prüfbitten","Neue Prüfbitten erscheinen hier."),0,1);
            var bar=new FlowLayoutPanel{Dock=DockStyle.Fill,FlowDirection=FlowDirection.RightToLeft,WrapContents=false};StyleButton(acceptAppeal,"Sperre aufheben",true);StyleButton(rejectAppeal,"Ablehnen");bar.Controls.Add(acceptAppeal);bar.Controls.Add(rejectAppeal);l.Controls.Add(bar,0,2);
            acceptAppeal.Click+=async(o,e)=>await DecideAppeal("accept");rejectAppeal.Click+=async(o,e)=>await DecideAppeal("reject");
            var lower=Surface();var b=MakeLayout(1,2,PanelColor);b.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));b.RowStyles.Add(new RowStyle(SizeType.Absolute,38));b.RowStyles.Add(new RowStyle(SizeType.Percent,100));lower.Controls.Add(b);b.Controls.Add(LabelText("Prüfverlauf",14,TextColor,true),0,0);Table(auditGrid,"Charakter","Entscheidung","Begründung","Datum");b.Controls.Add(new GridSurface(auditGrid,"Kein Prüfverlauf","Neue Entscheidungen werden protokolliert."),0,1);g.Controls.Add(lower,0,2);return p;
        }
        Panel BuildProgram(){
            var p=Page();var g=Section(p,1);g.RowStyles.Add(new RowStyle(SizeType.Percent,100));var box=Surface();g.Controls.Add(box,0,0);
            var l=MakeLayout(1,10,PanelColor);l.ColumnStyles.Add(new ColumnStyle(SizeType.Percent,100));foreach(int h in new[]{38,24,40,44,44,44,38,44,44,40})l.RowStyles.Add(new RowStyle(SizeType.Absolute,h));box.Controls.Add(l);
            l.Controls.Add(LabelText("Darstellung und Start",15,TextColor,true),0,0);l.Controls.Add(LabelText("Sprache",10,Muted),0,1);
            StyleCombo(language,false);foreach(string v in Lang.Names)language.Items.Add(v);language.SelectedIndex=Array.IndexOf(Lang.Codes,cfg.Language);l.Controls.Add(language,0,2);
            foreach(var t in new[]{trayToggle,updateToggle}){t.BackColor=PanelColor;t.Dock=DockStyle.Fill;}
            trayToggle.Text=Lang.T("Beim Minimieren in den Infobereich");trayToggle.Checked=cfg.Tray;l.Controls.Add(trayToggle,0,3);
            l.Controls.Add(LabelText("Programm-Updates: Windows App Installer",10,Muted),0,4);
            updateToggle.Text=Lang.T("Addon bei geschlossenem WoW automatisch aktualisieren");updateToggle.Checked=cfg.AutoUpdate;l.Controls.Add(updateToggle,0,5);
            SetupLabel(updateInfo,"Addon-Dateien werden nur bei geschlossenem WoW aktualisiert.",10,Muted);updateInfo.AutoEllipsis=true;l.Controls.Add(updateInfo,0,6);hint.SetToolTip(updateInfo,updateInfo.Text);StyleButton(updateButton,"Addon installieren / aktualisieren",true);updateButton.Width=310;l.Controls.Add(updateButton,0,7);updateButton.Click+=async(o,e)=>await CheckAddon(false);
            var save=new Button();StyleButton(save,"Programmeinstellungen speichern",true);save.Width=260;l.Controls.Add(save,0,8);save.Click+=(o,e)=>SaveProgram();
            l.Controls.Add(LabelText("Sprachwechsel wird beim Neustart des Clients geladen.",10,Muted),0,9);return p;
        }
        void RestoreWindow(){Show();WindowState=FormWindowState.Normal;Activate();if(trayIcon!=null)trayIcon.Visible=false;}
        void SaveProgram(){
            try{
                cfg.Tray=trayToggle.Checked;cfg.AutoUpdate=updateToggle.Checked;
                cfg.Language=Lang.Codes[Math.Max(0,language.SelectedIndex)];cfg.Save();status.Text=Lang.T("Programmeinstellungen gespeichert.");
                if(cfg.Language!=Lang.Code)status.Text=Lang.T("Sprachwechsel wird beim Neustart des Clients geladen.");
            }catch(Exception ex){status.Text=ex.Message;}
        }
        async Task CheckAddon(bool automatic){
            if(busy||updating||closing)return;
            if(automatic&&!cfg.AutoUpdate)return;
            if(!automatic&&MessageBox.Show("Addon aus dem installierten Paket nach WoW kopieren? Persönliche Einstellungen bleiben erhalten.","One Pull Portal Sync",MessageBoxButtons.YesNo)!=DialogResult.Yes)return;
            updating=true;Busy(true);
            try{
                string folder=automatic?cfg.Wow:wow.Text;
                string result=await Task.Run(()=>Updater.InstallAddon(folder,automatic));
                if(!closing){updateInfo.Text=result;hint.SetToolTip(updateInfo,result);if(!automatic)status.Text=result;}
            }catch(Exception ex){if(!closing){updateInfo.Text="Addon-Update: "+ex.Message;updateInfo.ForeColor=Gold;hint.SetToolTip(updateInfo,updateInfo.Text);if(!automatic)status.Text=updateInfo.Text;}}
            finally{updating=false;if(!closing)Busy(false);}
        }
        string DecisionNote(bool required){
            using(var f=new Form{Text=Lang.T("Begründung"),ClientSize=new Size(480,165),StartPosition=FormStartPosition.CenterParent,BackColor=Bg,ForeColor=TextColor,FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,MinimizeBox=false}){
                var box=new TextBox{Multiline=true,MaxLength=240,BackColor=Raised,ForeColor=TextColor,Bounds=new Rectangle(14,14,452,88)};
                var b=new Button{DialogResult=DialogResult.OK,Bounds=new Rectangle(310,115,156,34)};StyleButton(b,"Bestätigen",true);b.SetBounds(310,115,156,34);
                f.Controls.Add(box);f.Controls.Add(b);f.AcceptButton=b;Busy(true);
                if(f.ShowDialog(this)!=DialogResult.OK){Busy(false);return null;}
                if(required&&box.Text.Trim().Length<4){status.Text=Lang.T("Begründung erforderlich.");Busy(false);return null;}return box.Text.Trim();
            }
        }
        async Task SubmitAppeal(){
            if(busy)return;string name=appealName.Text.Trim(),note=appealNote.Text.Trim();if(name.Length<2||note.Length<4){status.Text=Lang.T("Name und Begründung erforderlich.");return;}
            var c=ReadConfig(false);Busy(true);try{await Task.Run(()=>Api.Call(c,"/v1/appeals",new Dictionary<string,object>{{"name",name},{"note",note}}));appealNote.Clear();}catch(Exception ex){status.Text=ex.Message;Busy(false);return;}Busy(false);await SyncNow(false);
        }
        async Task DecideAppeal(string action){
            if(busy||appealsGrid.SelectedRows.Count!=1)return;var item=Json.Obj(appealsGrid.SelectedRows[0].Tag);var note=DecisionNote(true);if(note==null)return;
            var c=ReadConfig(false);try{await Task.Run(()=>Api.Call(c,"/v1/admin/appeal",new Dictionary<string,object>{{"id",Json.Num(item,"id")},{"action",action},{"note",note}}));}catch(Exception ex){status.Text=ex.Message;Busy(false);return;}Busy(false);await SyncNow(false);
        }
        void DisplayCommunity(Dictionary<string,object>d,Dictionary<string,object>review){
            var v=Json.Obj(Json.Get(d,"community"));statToday.Text=Json.Num(v,"today").ToString("N0");statWeek.Text=Json.Num(v,"week").ToString("N0");statActive.Text=Json.Num(v,"active").ToString("N0");statAll.Text=Json.Num(Json.Obj(Json.Get(d,"stats")),"portals").ToString("N0");
            if(UpdateGrid(daysGrid,Json.Get(v,"days")))foreach(var obj in Json.Arr(Json.Get(v,"days"))){var row=Json.Obj(obj);AddRow(daysGrid,row,Json.Str(row,"day"),Json.Num(row,"portals").ToString("N0"));}
            if(UpdateGrid(citiesGrid,Json.Get(v,"destinations")))foreach(var obj in Json.Arr(Json.Get(v,"destinations"))){var row=Json.Obj(obj);AddRow(citiesGrid,row,Lang.City(Json.Str(row,"city")),Json.Num(row,"portals").ToString("N0"));}
            if(UpdateGrid(myAppeals,Json.Get(d,"my_appeals")))foreach(var obj in Json.Arr(Json.Get(d,"my_appeals"))){var row=Json.Obj(obj);AddRow(myAppeals,row,Json.Str(row,"name"),Lang.State(Json.Str(row,"status")),LocalDate(Json.Num(row,"created")));}
            if(review!=null){
                if(UpdateGrid(appealsGrid,Json.Get(review,"appeals"))){foreach(var obj in Json.Arr(Json.Get(review,"appeals"))){var row=Json.Obj(obj);AddRow(appealsGrid,row,Json.Str(row,"name"),Json.Str(row,"note"),LocalDate(Json.Num(row,"created")));}appealsGrid.ClearSelection();}
                if(UpdateGrid(auditGrid,Json.Get(review,"audit")))foreach(var obj in Json.Arr(Json.Get(review,"audit"))){var row=Json.Obj(obj);AddRow(auditGrid,row,Json.Str(row,"name"),Lang.State(Json.Str(row,"action")),Json.Str(row,"note"),LocalDate(Json.Num(row,"created")));}
            }else{appealsGrid.Rows.Clear();auditGrid.Rows.Clear();gridVersions.Remove(appealsGrid);gridVersions.Remove(auditGrid);}
        }
        public void PreviewPage(string page){
            SetAdminVisible(true);SetConnection(true);statToday.Text=statWeek.Text=statActive.Text=statAll.Text="0";statPortals.Text="0";statEntries.Text="0";statUsers.Text="0";statWater.Text="0 / 0";localStatus.Text="Lokal: 0 Portale · noch kein Export";status.Text="Verbunden · Vorschau (keine echten Daten)";
            Navigate(page);PerformLayout();
        }
        bool SaveUiConfig() {
            try {
                if(cfg.Url!=url.Text.Trim()||cfg.Token!=token.Text.Trim()){cfg.RegistrationPending=false;cfg.RevokeConsent();}
                cfg.Wow=wow.Text;cfg.Url=url.Text.Trim();cfg.Token=token.Text.Trim();
                cfg.ShareStats=cfg.HasConsent&&share.Checked;cfg.AutoSync=cfg.HasConsent&&auto.Checked;
                cfg.Save();return true;
            }catch(Exception ex){cfg.RevokeConsent();status.Text="Einstellungen nicht gespeichert: "+ex.Message;return false;}
        }
        Config ReadConfig(bool save=true) {if(save)SaveUiConfig();return new Config{Wow=cfg.Wow,Url=cfg.Url,Token=cfg.Token,ConsentUrl=cfg.ConsentUrl,RegistrationPending=cfg.RegistrationPending,ShareStats=cfg.ShareStats,AutoSync=cfg.AutoSync,AutoUpdate=cfg.AutoUpdate,Tray=cfg.Tray,Language=cfg.Language};}
        void Busy(bool value) {busy=value;syncButton.Enabled=sendButton.Enabled=approveButton.Enabled=rejectButton.Enabled=revokeButton.Enabled=appealButton.Enabled=acceptAppeal.Enabled=rejectAppeal.Enabled=updateButton.Enabled=rankingButton.Enabled=setupButton.Enabled=webCodeButton.Enabled=disconnectButton.Enabled=caseDetailsButton.Enabled=!value;url.ReadOnly=token.ReadOnly=wow.ReadOnly=value;}
        void DisplayLocal(LocalData d) {
            localStatus.Text=Lang.T("Lokal: ") +d.Portals+" "+Lang.T("Portale")+" · "+d.ExportCount+" "+Lang.T("Statistikdateien")+(d.ExportCount==0?" · "+Lang.T("Im Spiel /reload ausführen"):"")+(d.Skipped>0?" · "+d.Skipped+" "+Lang.T("Dateien noch nicht lesbar"):"");
            if(!candidate.Items.Cast<string>().SequenceEqual(d.Candidates)){
                string current=candidate.Text;candidate.Items.Clear();foreach(string name in d.Candidates)candidate.Items.Add(name);candidate.Text=current;
            }
        }
        async Task SyncNow(bool save=true) {
            if(busy||closing)return;Busy(true);status.Text=Lang.T("Synchronisiere …");
            var c=ReadConfig(save);
            try {
                var local=await Task.Run(()=>LocalData.Read(c.Wow));
                if(closing)return;
                DisplayLocal(local);
                if(!c.HasConsent){
                    SetConnection(false);ClientStatus.Write(c,"offline");status.Text=Lang.T("Community nicht verbunden · lokale Statistik aktualisiert");return;
                }
                if(c.RegistrationPending){
                    if(DateTime.UtcNow<nextRegistration){status.Text=Lang.T("Registrierung wird erneut versucht.");return;}
                    nextRegistration=DateTime.UtcNow.AddMinutes(1);
                    status.Text=Lang.T("Community wird verbunden …");
                    // Always confirm persistence, even after a disk error or interrupted request.
                    cfg.Save();
                    await Task.Run(()=>PublicRegistration.Register(c));
                    if(closing)return;
                    if(cfg.Url!=c.Url||cfg.Token!=c.Token)return;
                    cfg.RegistrationPending=false;
                    try{cfg.Save();}catch{cfg.RegistrationPending=true;throw;}
                    c.RegistrationPending=false;
                }
                var result=await Task.Run(()=>{
                    var dashboard=c.ShareStats&&local.Streams.Count>0?Api.Call(c,"/v1/sync",new Dictionary<string,object>{{"streams",local.Streams}}):Api.Call(c,"/v1/dashboard");
                    if(!c.ShareStats&&Json.Flag(Json.Obj(Json.Get(dashboard,"ranking")),"enabled"))dashboard=Api.Call(c,"/v1/ranking",new Dictionary<string,object>{{"enabled",false}});
                    Api.WriteSnapshot(c,dashboard);
                    return new SyncResult{Local=local,Dashboard=dashboard,Review=Json.Flag(dashboard,"admin")?Api.Call(c,"/v1/admin/reports"):null};
                });
                if(closing)return;
                last=result.Dashboard;DisplayDashboard(result.Dashboard,result.Review);SetConnection(true);ClientStatus.Write(c,"connected");
                status.Text=Lang.T("Verbunden")+" · "+DateTime.Now.ToString("HH:mm:ss")+" · "+(c.AutoSync?"10 s Auto-Sync":Lang.T("Manueller Sync"))+" · "+Lang.T("Neue Spieldaten bei /reload");
            } catch(Exception ex){if(!closing){SetConnection(false);status.Text=ex.Message;try{ClientStatus.Write(c,"offline");}catch{}}}
            finally {if(!closing)Busy(false);}
        }
        static string Reason(string cat) {string name;return Categories.TryGetValue(cat,out name)?Lang.T(name):Lang.T("Unbekannt");}
        static string LocalDate(long ts) {try{return new DateTime(1970,1,1,0,0,0,DateTimeKind.Utc).AddSeconds(ts).ToLocalTime().ToString("dd.MM.yyyy");}catch{return "—";}}
        readonly Dictionary<DataGridView,string> gridVersions=new Dictionary<DataGridView,string>();
        bool UpdateGrid(DataGridView grid,object data) {
            string key=Json.Serializer().Serialize(data),old;
            if(gridVersions.TryGetValue(grid,out old)&&old==key)return false;
            gridVersions[grid]=key;grid.Rows.Clear();return true;
        }
        void DisplayDashboard(Dictionary<string,object>d,Dictionary<string,object>review) {
            DisplayCommunity(d,review);DisplayRanking(d);var s=Json.Obj(Json.Get(d,"stats"));statPortals.Text=Json.Num(s,"portals").ToString("N0");statEntries.Text=Json.Num(d,"approved_count").ToString("N0");statUsers.Text=Json.Num(s,"contributors").ToString("N0");statWater.Text=Json.Num(s,"water").ToString("N0")+" / "+Json.Num(s,"food").ToString("N0");
            if(UpdateGrid(entries,Json.Get(d,"entries")))RenderEntries();if(UpdateGrid(mine,Json.Get(d,"my_reports")))foreach(object val in Json.Arr(Json.Get(d,"my_reports"))){var e=Json.Obj(val);string state=Json.Str(e,"status");AddRow(mine,e,Json.Str(e,"name"),Reason(Json.Str(e,"category")),Lang.State(state));}
            if(review!=null){SetAdminVisible(true);
                var cases=Json.Get(review,"cases")??Json.Get(review,"pending");
                if(UpdateGrid(pending,cases)){foreach(object val in Json.Arr(cases)){var e=Json.Obj(val);var notes=Json.Arr(Json.Get(e,"notes")).Select(x=>Json.Obj(x)).ToList();string reasons=notes.Count>0?String.Join(", ",notes.Select(x=>Reason(Json.Str(x,"category"))).Distinct()):Reason(Json.Str(e,"category"));string summary=notes.Count>0?String.Join(" · ",notes.Select(x=>Json.Str(x,"note")).Where(x=>x!="").Take(3)):Json.Str(e,"note");AddRow(pending,e,Json.Str(e,"name"),reasons,Json.Num(e,"pending_count").ToString(),summary);}pending.ClearSelection();}
                if(UpdateGrid(approved,Json.Get(review,"approved"))){foreach(object val in Json.Arr(Json.Get(review,"approved"))){var e=Json.Obj(val);AddRow(approved,e,Json.Str(e,"name"),Reason(Json.Str(e,"category")),LocalDate(Json.Num(e,"expires")));}approved.ClearSelection();}
            }else {SetAdminVisible(false);pending.Rows.Clear();approved.Rows.Clear();gridVersions.Remove(pending);gridVersions.Remove(approved);}
        }
        void RenderEntries(){entries.SuspendLayout();entries.Rows.Clear();foreach(object val in Json.Arr(Json.Get(last,"entries"))){var e=Json.Obj(val);string name=Json.Str(e,"name");if(name.IndexOf(search.Text,StringComparison.CurrentCultureIgnoreCase)<0)continue;AddRow(entries,e,name,Reason(Json.Str(e,"category")),LocalDate(Json.Num(e,"expires")));}entries.ResumeLayout();}
        async Task ReportNow() {
            if(busy)return;string name=candidate.Text.Trim();if(name.Length<2||name.Length>64){status.Text=Lang.T("Bitte vollständigen Charakternamen eingeben.");return;}
            string cat=Categories.First(k=>Lang.T(k.Value)==(string)category.SelectedItem).Key;string note=reportNote.Text.Trim();
            Busy(true);if(MessageBox.Show(name+" · "+Reason(cat)+"\n"+Lang.T("Meldung und Begründung nur zur Prüfung senden?"),Lang.T("Meldung bestätigen"),MessageBoxButtons.YesNo,MessageBoxIcon.Question)!=DialogResult.Yes){Busy(false);return;}
            var c=ReadConfig();try {await Task.Run(()=>Api.Call(c,"/v1/reports",new Dictionary<string,object>{{"name",name},{"category",cat},{"note",note}}));}catch(Exception ex){status.Text=ex.Message;Busy(false);return;}Busy(false);await SyncNow();
        }
        string CaseNotes(Dictionary<string,object> e){
            var notes=Json.Arr(Json.Get(e,"notes")).Select(x=>Json.Obj(x)).ToList();
            if(notes.Count==0)return Json.Str(e,"note");
            return String.Join("\n\n",notes.Select(x=>Reason(Json.Str(x,"category"))+" · "+LocalDate(Json.Num(x,"created"))+" · ID #"+Json.Num(x,"reporter_id")+"\n"+Json.Str(x,"note")))+"\n\n"+Lang.T("Verschiedene Zugangscodes sind keine verifizierten unabhängigen Personen.");
        }
        void ShowCase(){
            if(pending.SelectedRows.Count!=1)return;var e=Json.Obj(pending.SelectedRows[0].Tag);
            using(var f=new Form{Text=Json.Str(e,"name")+" · "+Json.Num(e,"pending_count")+" "+Lang.T("Zugänge"),ClientSize=new Size(510,350),StartPosition=FormStartPosition.CenterParent,BackColor=Bg,ForeColor=TextColor}){
                var box=new TextBox{Dock=DockStyle.Fill,Multiline=true,ReadOnly=true,ScrollBars=ScrollBars.Vertical,BackColor=Raised,ForeColor=TextColor,Text=CaseNotes(e)};f.Controls.Add(box);f.ShowDialog(this);
            }
        }
        string ChooseCaseCategory(Dictionary<string,object> e){
            var cats=Json.Arr(Json.Get(e,"notes")).Select(x=>Json.Str(Json.Obj(x),"category")).Where(x=>Categories.ContainsKey(x)).Distinct().ToList();
            if(cats.Count==0)return Json.Str(e,"category");if(cats.Count==1)return cats[0];
            using(var f=new Form{Text=Lang.T("Freigabegrund wählen"),ClientSize=new Size(420,122),StartPosition=FormStartPosition.CenterParent,BackColor=Bg,ForeColor=TextColor,FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,MinimizeBox=false}){
                var combo=new ComboBox();StyleCombo(combo,false);combo.Dock=DockStyle.Top;combo.Height=32;foreach(string cat in cats)combo.Items.Add(Reason(cat));combo.SelectedIndex=0;
                var ok=new Button{DialogResult=DialogResult.OK};StyleButton(ok,"Bestätigen",true);ok.Dock=DockStyle.Bottom;f.Controls.Add(combo);f.Controls.Add(ok);return f.ShowDialog(this)==DialogResult.OK?cats[combo.SelectedIndex]:null;
            }
        }
        async Task ReviewNow(string action) {
            if(busy)return;DataGridView source=action=="revoke"?approved:pending;if(source.SelectedRows.Count!=1){status.Text=Lang.T("Bitte einen Eintrag auswählen.");return;}
            var e=Json.Obj(source.SelectedRows[0].Tag);
            Busy(true);if(MessageBox.Show(Json.Str(e,"name")+": "+Lang.T(action=="approve"?"90 Tage freigeben":action=="reject_group"?"Alle offenen Meldungen ablehnen":action=="reject"?"Meldung ablehnen":"Freigabe zurücknehmen")+"?",Lang.T("Entscheidung bestätigen"),MessageBoxButtons.YesNo,MessageBoxIcon.Question)!=DialogResult.Yes){Busy(false);return;}
            var cat=action=="approve"?ChooseCaseCategory(e):null;if(action=="approve"&&cat==null){Busy(false);return;}var note=DecisionNote(action=="approve"||action=="reject_group");if(note==null)return;var body=new Dictionary<string,object>{{"action",action},{"note",note}};if(cat!=null)body["category"]=cat;if(action=="revoke")body["name"]=Json.Str(e,"name");else body["id"]=Json.Num(e,"id");
            var c=ReadConfig();Busy(true);try{await Task.Run(()=>Api.Call(c,"/v1/admin/review",body));}catch(Exception ex){status.Text=ex.Message;Busy(false);return;}Busy(false);await SyncNow();
        }
    }
    static class Program {
        static int SelfTest() {
            try {
                string input="OnePullPortalDB = { [\"private\"] = \"secret\" }\nOnePullPortalSyncDB = { [\"schema\"]=1, [\"id\"]=\"123456789012-abc\", [\"portals\"]=15, [\"water\"]=40, [\"food\"]=0, [\"candidates\"]={ \"Test Kunde\", [2]=\"Other Name\" } }";
                var e=LuaExport.Parse(input);if(Json.Num(e,"portals")!=15||Json.Obj(Json.Get(e,"candidates")).Count!=2||e.ContainsKey("private"))return 1;
                if(Api.LuaQuote("a\"b\\c\n")!="\"a\\\"b\\\\c\\010\"")return 2;
                try{Api.Endpoint("http://example.org","/v1/dashboard");return 3;}catch(InvalidOperationException){}
                Api.Endpoint("http://127.0.0.1:8791","/v1/dashboard");
                string tmp=Path.Combine(Path.GetTempPath(),"opp-status-test-"+Guid.NewGuid().ToString("N"));
                try{
                    string dir=Path.Combine(tmp,"Interface","AddOns","OnePullPortal");Directory.CreateDirectory(dir);
                    string file=Path.Combine(dir,"ClientStatus.lua");File.WriteAllText(file,"");
                    try{Updater.ValidateGameFolder(tmp);return 11;}catch(InvalidDataException){}
                    try{Updater.ValidateGameFolder("");return 12;}catch(InvalidDataException){}
                    var cfg=new Config{Wow=tmp};foreach(string state in new[]{"connected","offline","closed"}){ClientStatus.Write(cfg,state);if(!File.ReadAllText(file).Contains("state=\""+state+"\""))return 5;}
                    if(ClientStatus.Interval!=10000)return 6;
                }finally{if(Directory.Exists(tmp))Directory.Delete(tmp,true);}
                if(!Updater.TestDeployment())return 7;
                var fresh=PublicRegistration.Create(@"C:\WoW");var another=PublicRegistration.Create(fresh.Wow);
                if(!fresh.RegistrationPending||fresh.HasConsent||fresh.AutoSync||fresh.AutoUpdate||fresh.ShareStats||!PublicRegistration.IsPublic(fresh)||fresh.Token==another.Token||!Regex.IsMatch(fresh.Token,@"^opp_[A-Za-z0-9_-]{43}$"))return 9;
                try{Api.Call(fresh,"/v1/dashboard");return 13;}catch(InvalidOperationException){}
                fresh.GrantConsent();if(!fresh.HasConsent)return 14;
                fresh.Url="http://127.0.0.1:8791";if(fresh.HasConsent)return 15;
                try{PublicRegistration.Register(fresh);return 10;}catch(InvalidOperationException){}
                fresh.GrantConsent();fresh.ShareStats=true;fresh.AutoSync=true;fresh.RevokeConsent();
                if(fresh.HasConsent||fresh.ShareStats||fresh.AutoSync)return 16;
                foreach(string lang in Lang.Codes)using(var f=new MainForm(true,lang)){foreach(string page in new[]{"Community","Rangliste","Blacklist","Meldungen","Einstellungen","Prüfung","Einspruch","Verlauf","Programm"})f.PreviewPage(page);}return 0;
            }catch{return 4;}
        }
        [STAThread] static void Main(string[] args) {
            Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);
            if(args.Contains("--selftest")){Environment.Exit(SelfTest());return;}
            if(args.Length==3&&args[0]=="--preview"){
                using(var f=new MainForm(true)){
                    f.ShowInTaskbar=false;f.StartPosition=FormStartPosition.Manual;f.Location=new Point(-16000,-16000);f.Show();f.PreviewPage(args[1]);Application.DoEvents();
                    using(var bitmap=new Bitmap(f.Width,f.Height)){f.DrawToBitmap(bitmap,new Rectangle(0,0,bitmap.Width,bitmap.Height));bitmap.Save(args[2],System.Drawing.Imaging.ImageFormat.Png);}
                }return;
            }
            bool created;using(var mutex=new System.Threading.Mutex(true,"Local\\OnePullPortalSync",out created)){if(created)Application.Run(new MainForm());}
        }
    }
}
