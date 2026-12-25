from pathlib import Path
import hashlib,re,xml.etree.ElementTree as ET
root=Path(__file__).resolve().parent.parent
cs="\n".join(p.read_text(encoding="utf-8") for p in (root/"windows").glob("*.cs"))
for forbidden in ("Assembly.Load", "Assembly.LoadFile","InvokeMember(", "Process.Start(", "Application.Restart(", "--apply-release", "--verify-release", "/v1/release", "apply.exe", "Registry.CurrentUser", "WScript.Shell"):
    assert forbidden not in cs, forbidden
expected=dict(re.findall(r'\{"([^"]+)","([a-f0-9]{64})"\}',(root/"windows/AddonHashes.cs").read_text(encoding="utf-8")))
assert len(expected)==9
assert set(expected)=={p.name for p in (root/"addon").iterdir()}
for name,want in expected.items():assert hashlib.sha256((root/"addon"/name).read_bytes()).hexdigest()==want
manifest=ET.parse(root/"packaging/AppxManifest.xml").getroot()
f="{http://schemas.microsoft.com/appx/manifest/foundation/windows10}"
i=manifest.find(f+"Identity").attrib
assert i["Version"]=="1.0.4.0" and i["ProcessorArchitecture"]=="x64"
template=ET.parse(root/"packaging/OnePullPortalSync.appinstaller.template").getroot()
a="{http://schemas.microsoft.com/appx/appinstaller/2018}"
m=template.find(a+"MainPackage").attrib
assert all(m[k]==i[k] for k in ("Name","Publisher","Version","ProcessorArchitecture"))
assert template.find(a+"UpdateSettings/"+a+"AutomaticBackgroundTask") is not None
assert template.find(a+"UpdateSettings/"+a+"ForceUpdateFromAnyVersion") is None
assert template.attrib["Uri"].startswith("https://") and m["Uri"].startswith("https://")
print("PASS: fixed nine text files with build hashes; no custom executable updater/launcher/Reflection/Run entry; package and appinstaller identity match; only forward OS-based updates.")

assert 'if(!cfg.HasConsent)throw' in cs
assert 'if(!c.HasConsent)' in cs
assert 'ConsentUrl=Json.Str(d,"consentUrl")' in cs
assert 'cfg.RevokeConsent()' in cs
assert 'RegistrationPending=true,AutoSync=false,AutoUpdate=false,ShareStats=false' in cs
print("PASS: consent guards, default opt-out and revocation present (static checks only).")
