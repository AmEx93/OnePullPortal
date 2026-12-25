using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace OnePullPortalSync {
    // Desktop binary installation/update is exclusively the responsibility of
    // Windows App Installer and the signed MSIX package. This class only copies
    // the nine known text addon files from the installed package.
    static class Updater {
        internal static readonly Version Installed=new Version(1,0,4);
        static readonly UTF8Encoding Utf8=new UTF8Encoding(false);
        public static bool GameRunning() {
            foreach(var p in Process.GetProcesses())using(p){
                try{if(!p.ProcessName.Equals("WowVoiceProxy",StringComparison.OrdinalIgnoreCase)&&(p.ProcessName.StartsWith("Wow",StringComparison.OrdinalIgnoreCase)||p.ProcessName.StartsWith("World of Warcraft",StringComparison.OrdinalIgnoreCase)))return true;}
                catch{}
            }
            return false;
        }
        public static string ValidateGameFolder(string folder){
            if(String.IsNullOrWhiteSpace(folder))throw new InvalidDataException("WoW-Ordner fehlt.");
            string root=Path.GetFullPath(folder.Trim());
            if(!Directory.Exists(root))throw new DirectoryNotFoundException("WoW-Ordner nicht gefunden.");
            string forever=Path.Combine(root,"_forever_");if(Directory.Exists(forever))root=forever;
            ValidateTree(root);
            if(!Directory.GetFiles(root,"Wow*.exe",SearchOption.TopDirectoryOnly).Any(x=>!Path.GetFileName(x).Equals("WowVoiceProxy.exe",StringComparison.OrdinalIgnoreCase)))throw new InvalidDataException("Bitte WoW-Forever-Spielordner wählen.");
            return root;
        }
        static void ValidateTree(string path){
            for(string p=Path.GetFullPath(path);!String.IsNullOrEmpty(p);p=Path.GetDirectoryName(p))
                if((Directory.Exists(p)||File.Exists(p))&&(File.GetAttributes(p)&FileAttributes.ReparsePoint)!=0)
                    throw new IOException("Verknüpfter Pfad nicht unterstützt: "+p);
        }
        static Version TocVersion(string file){
            ValidateTree(file);
            var m=Regex.Match(File.ReadAllText(file),@"(?m)^## Version:\s*(\d+\.\d+\.\d+)");
            if(!m.Success)throw new IOException("Vorhandene Addon-Version nicht erkennbar. Keine Dateien ersetzt.");
            return new Version(m.Groups[1].Value);
        }
        static string Hash(byte[] bytes){using(var sha=SHA256.Create())return BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-","").ToLowerInvariant();}
        internal static Dictionary<string,byte[]> ReadAddon(string source){
            ValidateTree(source);
            var files=new Dictionary<string,byte[]>(StringComparer.OrdinalIgnoreCase);
            foreach(var expected in AddonHashes.Files){
                string path=Path.Combine(source,expected.Key);
                ValidateTree(path);
                if(new FileInfo(path).Length>1000000)throw new InvalidDataException("Addon-Datei zu groß.");
                byte[] data=File.ReadAllBytes(path);
                if(Hash(data)!=expected.Value)throw new InvalidDataException("Addon-Datei stimmt nicht mit dem Build überein: "+expected.Key);
                files.Add(expected.Key,data);
            }
            return files;
        }
        public static string InstallAddon(string folder,bool existingOnly){
            if(GameRunning())return "WoW läuft – Addon-Update wartet.";
            string root=ValidateGameFolder(folder);
            string addon=Path.Combine(root,"Interface","AddOns","OnePullPortal");
            // No EXE is downloaded, extracted, copied, replaced or launched.
            var files=ReadAddon(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"Addon"));
            return InstallTo(addon,files,existingOnly,GameRunning,delegate{});
        }
        // Internal testable transaction; the production caller resolves and checks
        // the actual WoW folder and supplies the fixed package payload only.
        internal static string InstallTo(string addon,Dictionary<string,byte[]> files,bool existingOnly,Func<bool> gameRunning,Action beforeCommit){
            ValidateTree(addon);
            string toc=Path.Combine(addon,"OnePullPortal.toc");
            if(gameRunning())return "WoW läuft – Addon-Update wartet.";
            if(!File.Exists(toc)){
                if(existingOnly)return "Addon nicht installiert. Installation im Programm-Menü starten.";
                if(Directory.Exists(addon)&&Directory.GetFileSystemEntries(addon).Length>0)throw new IOException("Unvollständiger Addon-Ordner. Bitte zuerst manuell prüfen.");
            }else{
                Version old=TocVersion(toc);
                if(old>Installed)throw new IOException("Neuere Addon-Version vorhanden. Kein Downgrade.");
                if(old==Installed&&existingOnly)return "Addon ist aktuell.";
            }
            if(files.Count!=AddonHashes.Files.Count||files.Keys.Any(n=>!AddonHashes.Files.ContainsKey(n)))throw new InvalidDataException("Unzulässige Addon-Dateiliste.");
            foreach(var f in files)if(Hash(f.Value)!=AddonHashes.Files[f.Key])throw new InvalidDataException("Ungültiger Addon-Hash.");
            var writes=new Dictionary<string,byte[]>(files,StringComparer.OrdinalIgnoreCase);
            foreach(var stub in new Dictionary<string,string>{
                {"CommunitySnapshot.lua","local _, P = ...\nP.communitySnapshot={schema=1,realm=\"forever-eu-pvp\",updated=0,entries={}}\n"},
                {"ClientStatus.lua","local _, P = ...\nP.clientStatus={schema=1,state=\"unknown\",checked=0}\n"}})
                if(!File.Exists(Path.Combine(addon,stub.Key)))writes.Add(stub.Key,Utf8.GetBytes(stub.Value));
            foreach(string name in writes.Keys)ValidateTree(Path.Combine(addon,name));
            if(gameRunning())return "WoW läuft – Addon-Update wartet.";
            string backup=Path.Combine(Path.GetDirectoryName(addon),".OnePullPortal-backup-"+DateTime.Now.ToString("yyyyMMdd-HHmmss")+"-"+Guid.NewGuid().ToString("N"));
            var changed=new List<KeyValuePair<string,string>>();
            try{
                Directory.CreateDirectory(addon);
                foreach(var f in writes.OrderBy(x=>x.Key=="OnePullPortal.toc"?1:0)){
                    if(gameRunning())throw new IOException("WoW wurde während des Updates gestartet.");
                    string target=Path.Combine(addon,f.Key),saved=null;
                    ValidateTree(target);
                    if(File.Exists(target)){Directory.CreateDirectory(backup);saved=Path.Combine(backup,f.Key);File.Copy(target,saved);}
                    changed.Add(new KeyValuePair<string,string>(target,saved));
                    string temp=target+".opp-"+Guid.NewGuid().ToString("N");
                    try{
                        using(var output=new FileStream(temp,FileMode.CreateNew,FileAccess.Write,FileShare.None)){output.Write(f.Value,0,f.Value.Length);output.Flush(true);}
                        beforeCommit();
                        if(gameRunning())throw new IOException("WoW wurde während des Updates gestartet.");
                        if(File.Exists(target))File.Replace(temp,target,null);else File.Move(temp,target);
                    }finally{if(File.Exists(temp))File.Delete(temp);}
                }
                return "Addon "+Installed+" installiert / aktualisiert.";
            }catch{
                bool restored=true;
                foreach(var item in changed.AsEnumerable().Reverse()){
                    try{if(item.Value==null){if(File.Exists(item.Key))File.Delete(item.Key);}else File.Copy(item.Value,item.Key,true);}
                    catch{restored=false;}
                }
                if(!restored)throw new IOException("Rollback nicht vollständig. Sicherung: "+backup);
                throw;
            }
        }
        internal static bool TestDeployment(){
            string root=Path.Combine(Path.GetTempPath(),"opp-addon-test-"+Guid.NewGuid().ToString("N"));
            try{
                string target=Path.Combine(root,"Interface","AddOns","OnePullPortal");
                var f=ReadAddon(Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"Addon"));
                if(!InstallTo(target,f,true,()=>false,delegate{}).Contains("nicht installiert"))return false;
                if(!InstallTo(target,f,false,()=>true,delegate{}).Contains("wartet")||Directory.Exists(target))return false;
                InstallTo(target,f,false,()=>false,delegate{});
                string toc=Path.Combine(target,"OnePullPortal.toc"),snapshot=Path.Combine(target,"CommunitySnapshot.lua"),status=Path.Combine(target,"ClientStatus.lua");
                File.WriteAllText(snapshot,"keep snapshot");File.WriteAllText(status,"keep status");
                File.WriteAllText(toc,"## Version: 1.0.3");
                InstallTo(target,f,true,()=>false,delegate{});
                if(File.ReadAllText(snapshot)!="keep snapshot"||File.ReadAllText(status)!="keep status"||TocVersion(toc)!=Installed)return false;
                File.WriteAllText(toc,"## Version: 9.0.0");
                try{InstallTo(target,f,true,()=>false,delegate{});return false;}catch(IOException){}
                File.WriteAllText(toc,"## Version: 1.0.3");
                File.WriteAllText(Path.Combine(target,"Data.lua"),"keep data");int n=0;
                try{InstallTo(target,f,true,()=>false,delegate{if(++n==2)throw new IOException("simulated failure");});return false;}catch(IOException){}
                if(File.ReadAllText(Path.Combine(target,"Data.lua"))!="keep data"||File.ReadAllText(toc)!="## Version: 1.0.3")return false;
                var tampered=new Dictionary<string,byte[]>(f);tampered["Data.lua"]=Utf8.GetBytes("invalid");
                try{InstallTo(target,tampered,false,()=>false,delegate{});return false;}catch(InvalidDataException){}
                return true;
            }finally{if(Directory.Exists(root))Directory.Delete(root,true);}
        }
    }
}
