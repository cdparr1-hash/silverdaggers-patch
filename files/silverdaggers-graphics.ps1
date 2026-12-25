# Silver Daggers - new armor, weapons and monsters.
# Makes the new graphics on this PC from the player's own live EverQuest (only reads it, never changes it), following silverdaggers-graphics.dat.
# If the graphics pack was already installed, there is nothing to do. Called by silverdaggers-patcher.ps1. Returns $true when the game may start.
# live-folder.txt in the EverQuest folder (one line: the live EverQuest folder) is used first, if it exists.
param([string]$Game = $PSScriptRoot, [string]$Live = '', [switch]$NoSearch)
$ErrorActionPreference = 'Stop'
$dat = Join-Path $Game 'silverdaggers-graphics.dat'
# the normal start: everything was made before and is still there
$state = Join-Path $Game 'silverdaggers-graphics.txt'
if (Test-Path -LiteralPath $state) {
    $lines = [IO.File]::ReadAllLines($state)
    if ($lines[1] -eq "recipe`t$((Get-FileHash -LiteralPath $dat -Algorithm SHA256).Hash.ToLower())") {
        $ok = $lines.Count -gt 100
        foreach ($l in $lines) { $p = $l.Split("`t"); if ($p[0] -eq 'made') { $i = New-Object IO.FileInfo ([IO.Path]::Combine($Game, $p[1])); if (-not $i.Exists -or $i.Length -ne [long]$p[2]) { $ok = $false; break } } }
        if ($ok) { return $true }
    }
}
Add-Type -ReferencedAssemblies System.Core -TypeDefinition @'
using System;using System.Collections.Generic;using System.IO;using System.IO.Compression;using System.Linq;using System.Security.Cryptography;using System.Text;using System.Threading;using System.Threading.Tasks;
public class SdPfs{
 byte[] d;public Dictionary<string,int[]> E=new Dictionary<string,int[]>();
 static byte[] Inflate(byte[] d,int off,int size){var o=new byte[size];int at=0;while(at<size){int c=BitConverter.ToInt32(d,off),r=BitConverter.ToInt32(d,off+4);off+=8;using(var z=new DeflateStream(new MemoryStream(d,off+2,c-2),CompressionMode.Decompress)){int n=0,k;while(n<r&&(k=z.Read(o,at+n,r-n))>0)n+=k;if(n!=r)throw new InvalidDataException();}at+=r;off+=c;}return o;}
 public SdPfs(string f){d=File.ReadAllBytes(f);int dir=BitConverter.ToInt32(d,0),n=BitConverter.ToInt32(d,dir);var l=new List<int[]>();byte[] nb=null;for(int i=0;i<n;i++){int p=dir+4+i*12;int o=BitConverter.ToInt32(d,p+4),s=BitConverter.ToInt32(d,p+8);if(BitConverter.ToUInt32(d,p)==0x61580AC9)nb=Inflate(d,o,s);else l.Add(new[]{o,s});}
  l.Sort((a,b)=>a[0].CompareTo(b[0]));int q=4,c=BitConverter.ToInt32(nb,0);for(int i=0;i<c&&i<l.Count;i++){int len=BitConverter.ToInt32(nb,q);q+=4;E[Encoding.ASCII.GetString(nb,q,len-1).ToLower()]=l[i];q+=len;}}
 public byte[] Get(string n){int[] e;return E.TryGetValue(n,out e)?Inflate(d,e[0],e[1]):null;}
 static uint Crc(string n){uint c=0;foreach(byte b in Encoding.ASCII.GetBytes(n+"\0")){c^=(uint)b<<24;for(int i=0;i<8;i++)c=(c&0x80000000)!=0?(c<<1)^0x04C11DB7:c<<1;}return c;}
 static void Deflate(Stream o,byte[] x){for(int i=0;i<x.Length;i+=8192){int n=Math.Min(8192,x.Length-i);var m=new MemoryStream();m.WriteByte(0x78);m.WriteByte(0x9C);using(var z=new DeflateStream(m,CompressionLevel.Optimal,true))z.Write(x,i,n);uint a=1,b=0;for(int k=0;k<n;k++){a=(a+x[i+k])%65521;b=(b+a)%65521;}
  m.Write(new[]{(byte)(b>>8),(byte)b,(byte)(a>>8),(byte)a},0,4);o.Write(BitConverter.GetBytes((int)m.Length),0,4);o.Write(BitConverter.GetBytes(n),0,4);o.Write(m.GetBuffer(),0,(int)m.Length);}}
 public static void Pack(string dst,Dictionary<string,byte[]> fs){var o=new MemoryStream();o.Write(new byte[12],0,12);var e=new List<uint[]>();var nm=new MemoryStream();nm.Write(BitConverter.GetBytes(fs.Count),0,4);
  foreach(var f in fs.OrderBy(x=>x.Key,StringComparer.Ordinal)){e.Add(new[]{Crc(f.Key),(uint)o.Position,(uint)f.Value.Length});Deflate(o,f.Value);nm.Write(BitConverter.GetBytes(f.Key.Length+1),0,4);nm.Write(Encoding.ASCII.GetBytes(f.Key+"\0"),0,f.Key.Length+1);}
  var nb=nm.ToArray();var ne=new[]{0x61580AC9u,(uint)o.Position,(uint)nb.Length};Deflate(o,nb);uint dir=(uint)o.Position;e=e.OrderBy(x=>x[0]).ToList();e.Add(ne);o.Write(BitConverter.GetBytes(e.Count),0,4);foreach(var x in e)foreach(var v in x)o.Write(BitConverter.GetBytes(v),0,4);
  o.Write(Encoding.ASCII.GetBytes("STEVE"),0,5);o.Write(BitConverter.GetBytes(0x4D6D5EB0),0,4);o.Position=0;o.Write(BitConverter.GetBytes(dir),0,4);o.Write(Encoding.ASCII.GetBytes("PFS "),0,4);o.Write(BitConverter.GetBytes(0x00020000),0,4);using(var w=File.Create(dst))w.Write(o.GetBuffer(),0,(int)o.Length);}
}
public class SdPart{public string Name,Src,SrcName;public byte[] Sum,Data;public int Op;}
public class SdFile{public string Path;public int Kind,Size;public byte[] Sha,Data;public List<SdPart> Parts;public bool List{get{return Kind==2;}}}
public class SdGraphics{
 static readonly Encoding L=Encoding.GetEncoding(28591);public List<SdFile> Files=new List<SdFile>();public string Sum="";
 public volatile int Done,Total;public volatile string Now="";public List<string> Missing=new List<string>();public int Made;
 string game,live;string Back{get{return Path.Combine(game,"silverdaggers-backup","graphics-pack");}}string State{get{return Path.Combine(game,"silverdaggers-graphics.txt");}}
 public SdGraphics(string g,string dat){game=g;var raw=File.ReadAllBytes(dat);if(L.GetString(raw,0,8)!="SDGFX001")throw new Exception("silverdaggers-graphics.dat is damaged");using(var h=SHA256.Create())Sum=BitConverter.ToString(h.ComputeHash(raw)).Replace("-","").ToLower();
  var m=new MemoryStream();using(var z=new DeflateStream(new MemoryStream(raw,8,raw.Length-8),CompressionMode.Decompress))z.CopyTo(m);m.Position=0;var r=new BinaryReader(m);Func<string> S=()=>L.GetString(r.ReadBytes(r.ReadUInt16()));int n=r.ReadInt32();
  for(int i=0;i<n;i++){var f=new SdFile{Path=S().Replace('/','\\'),Kind=r.ReadByte()};if(f.Path.Contains("..")||Path.IsPathRooted(f.Path))throw new Exception("bad path");
   if(f.Kind==0){f.Size=r.ReadInt32();f.Sha=r.ReadBytes(32);}else if(f.Kind==2)f.Data=r.ReadBytes(r.ReadInt32());else if(f.Kind==3){f.Sha=r.ReadBytes(32);f.Size=r.ReadInt32();f.Data=r.ReadBytes(f.Size);}
   else{f.Size=r.ReadInt32();int c=r.ReadInt32();f.Parts=new List<SdPart>(c);for(int k=0;k<c;k++){var p=new SdPart{Name=S(),Sum=r.ReadBytes(8),Src=S(),SrcName=S(),Op=r.ReadByte()};if(p.Op==3)p.Data=r.ReadBytes(3);else if(p.Op==2)p.Data=r.ReadBytes(r.ReadInt32());else if(p.Op==1){long a=m.Position;int o=r.ReadInt32();while(o-->0){int l=r.ReadInt32();m.Position+=l+8;}int len=(int)(m.Position-a);m.Position=a;p.Data=r.ReadBytes(len);}f.Parts.Add(p);}}
   Files.Add(f);}}
 string G(SdFile f){return Path.Combine(game,f.Path);}
 // sizes of what we made ourselves (a rebuilt archive can be packed a little differently than the one in the pack)
 Dictionary<string,long> Mine(){var o=new Dictionary<string,long>(StringComparer.OrdinalIgnoreCase);if(File.Exists(State))foreach(var l in File.ReadAllLines(State)){var p=l.Split('\t');long v;if(p.Length==3&&p[0]=="made"&&long.TryParse(p[2],out v))o[p[1]]=v;}return o;}
 // after a new recipe: files made from an older one can have the right size and old contents, so look inside
 HashSet<string> stale=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
 public void Check(){Parallel.ForEach(Files.Where(x=>x.Kind==1||x.Kind==3),new ParallelOptions{MaxDegreeOfParallelism=Math.Max(1,Math.Min(4,Environment.ProcessorCount-1))},f=>{var d=G(f);if(!File.Exists(d))return;bool ok=false;try{if(f.Kind==3)ok=new FileInfo(d).Length==f.Size&&Same(Sha2(File.ReadAllBytes(d)),f.Sha,32);
   else{var a=new SdPfs(d);ok=a.E.Count==f.Parts.Count&&f.Parts.All(p=>{var b=a.Get(p.Name);return b!=null&&Same(Sha1(b),p.Sum,8);});}}catch(Exception){}if(!ok)lock(stale)stale.Add(f.Path);});}
 List<SdFile> Need(){var mine=Keepers??Mine();var o=new List<SdFile>();foreach(var f in Files.Where(x=>!x.List)){var i=new FileInfo(G(f));long s;if(!stale.Contains(f.Path)&&i.Exists&&(i.Length==f.Size||mine.TryGetValue(f.Path,out s)&&s==i.Length))continue;o.Add(f);}return o;}
 public int NeedCount(){return Need().Count(x=>x.Kind<2);}
 public long NeedBytes(){return Need().Sum(x=>(long)x.Size);}
 static bool Same(byte[] a,byte[] b,int n){for(int i=0;i<n;i++)if(a[i]!=b[i])return false;return true;}
 static byte[] Sha1(byte[] b){using(var h=SHA1.Create())return h.ComputeHash(b);}static byte[] Sha2(byte[] b){using(var h=SHA256.Create())return h.ComputeHash(b);}
 static ushort Dye(ushort c,double r,double g,double b){double R=((c>>11)&31)/31.0,Gr=((c>>5)&63)/63.0,B=(c&31)/31.0,l=0.3*R+0.59*Gr+0.11*B;double k=1.55;Func<double,double,double> f=(o,t)=>{double v=0.8*l*t*k+0.2*o*(0.35+0.65*t);return v<0?0:v>1?1:v;};return (ushort)(((int)Math.Round(f(R,r)*31)<<11)|((int)Math.Round(f(Gr,g)*63)<<5)|(int)Math.Round(f(B,b)*31));}
 static ushort Black(ushort c){double R=((c>>11)&31)/31.0,Gr=((c>>5)&63)/63.0,B=(c&31)/31.0,l=0.3*R+0.59*Gr+0.11*B,x=Math.Min(1,Math.Max(0,(l-0.05)/0.60)),v=(235*Math.Pow(x,1.6)+6)/255.0;int q=(int)Math.Round(v*31);return (ushort)((q<<11)|(Math.Min(63,q*2+(q>15?1:0))<<5)|q);}
 static byte[] Recolor(byte[] d,Func<ushort,ushort> px){var o=(byte[])d.Clone();var cc=Encoding.ASCII.GetString(d,84,4);int bs=cc=="DXT1"?8:16,co=cc=="DXT1"?0:8;
  for(int p=128;p+bs<=d.Length;p+=bs){int q=p+co;ushort a0=BitConverter.ToUInt16(d,q),a1=BitConverter.ToUInt16(d,q+2),n0=px(a0),n1=px(a1);uint ix=BitConverter.ToUInt32(d,q+4);bool four=bs==16||a0>a1;
   if(four){if(n0<n1){var t=n0;n0=n1;n1=t;ix^=0x55555555;}else if(n0==n1&&bs==8)ix=0;}else if(n0>n1){var t=n0;n0=n1;n1=t;uint y=0;for(int i=0;i<16;i++){uint v=(ix>>(2*i))&3;if(v<2)v^=1;y|=v<<(2*i);}ix=y;}
   Buffer.BlockCopy(BitConverter.GetBytes(n0),0,o,q,2);Buffer.BlockCopy(BitConverter.GetBytes(n1),0,o,q+2,2);Buffer.BlockCopy(BitConverter.GetBytes(ix),0,o,q+4,4);}return o;}
 static byte[] Apply(SdPart p,byte[] s){if(p.Op==0)return s;if(p.Op==3)return Recolor(s,c=>Dye(c,p.Data[0]/255.0,p.Data[1]/255.0,p.Data[2]/255.0));if(p.Op==4)return Recolor(s,Black);if(p.Op==2){var m=new MemoryStream(s.Length);using(var z=new DeflateStream(new MemoryStream(p.Data),CompressionMode.Decompress))z.CopyTo(m);var x=m.ToArray();if(s.Length!=x.Length)return null;for(int i=0;i<x.Length;i++)x[i]^=s[i];return x;}
  var o=new MemoryStream(s.Length+256);int q=4,n=BitConverter.ToInt32(p.Data,0);while(n-->0){int l=BitConverter.ToInt32(p.Data,q);o.Write(p.Data,q+4,l);q+=4+l;int a=BitConverter.ToInt32(p.Data,q),c=BitConverter.ToInt32(p.Data,q+4);q+=8;if(a<0||a+c>s.Length)return null;o.Write(s,a,c);}return o.ToArray();}
 // the live game first, then the pack's own originals in the game folder
 IEnumerable<string> Places(string rel){if(live!="")yield return Path.Combine(live,rel);yield return Path.Combine(game,rel);}
 bool Make(SdFile f,string tmp){
  if(f.Kind==3){File.WriteAllBytes(tmp,f.Data);return true;}
  if(f.Kind==0){foreach(var p in Places(f.Path)){var i=new FileInfo(p);if(!i.Exists||i.Length!=f.Size)continue;var b=File.ReadAllBytes(p);if(!Same(Sha2(b),f.Sha,32))continue;File.WriteAllBytes(tmp,b);return true;}return false;}
  var open=new Dictionary<string,SdPfs>();var o=new Dictionary<string,byte[]>();
  foreach(var p in f.Parts){byte[] got=null;foreach(var w in Places(p.Src)){SdPfs a;if(!open.TryGetValue(w,out a)){a=null;try{if(File.Exists(w))a=new SdPfs(w);}catch(Exception){}open[w]=a;}if(a==null)continue;byte[] s;try{s=a.Get(p.SrcName);}catch(Exception){continue;}if(s==null)continue;var x=Same(Sha1(s),p.Sum,8)?s:Apply(p,s);if(x!=null&&Same(Sha1(x),p.Sum,8)){got=x;break;}}if(got==null)return false;o[p.Name]=got;}
  SdPfs.Pack(tmp,o);return true;}
 static void Put(string tmp,string dest){if(File.Exists(dest)){File.SetAttributes(dest,FileAttributes.Normal);File.Delete(dest);}File.Move(tmp,dest);}
 static string Merge(string old,string add,bool ini){var sb=new StringBuilder(old);if(old.Length>0&&!old.EndsWith("\n"))sb.Append("\r\n");Func<string,string> t=x=>x.TrimEnd('\r','\n');bool any=false;
  if(!ini){var have=new HashSet<string>(old.Split('\n').Select(t),StringComparer.OrdinalIgnoreCase);foreach(var l in add.Split('\n').Select(t))if(l.Length>0&&have.Add(l)){sb.Append(l).Append("\r\n");any=true;}return any?sb.ToString():old;}
  var sec=new HashSet<string>(old.Split('\n').Select(x=>x.Trim()).Where(x=>x.StartsWith("[")),StringComparer.OrdinalIgnoreCase);bool on=false;foreach(var l in add.Split('\n').Select(t)){if(l.Trim().StartsWith("["))on=sec.Add(l.Trim());if(on){sb.Append(l).Append("\r\n");any=true;}}return any?sb.ToString():old;}
 // keeps the original of a replaced file, and writes down new files: the graphics pack's own Undo works for these too
 readonly object gate=new object();HashSet<string> made;
 void Keep(SdFile f){var d=G(f);var b=Path.Combine(Back,f.Path);var log=Path.Combine(Back,"installed.txt");lock(gate){Directory.CreateDirectory(Back);if(made==null){if(!File.Exists(log))File.WriteAllText(log,"Silver Daggers graphics pack. Needed for Undo, please keep.\r\n");made=new HashSet<string>(File.ReadAllLines(log).Where(x=>x.StartsWith("new\t")).Select(x=>x.Substring(4)),StringComparer.OrdinalIgnoreCase);}
   if(File.Exists(b)||made.Contains(f.Path))return;if(!File.Exists(d)){made.Add(f.Path);File.AppendAllText(log,"new\t"+f.Path+"\r\n");}else{Directory.CreateDirectory(Path.GetDirectoryName(b));File.Copy(d,b+".part",true);File.Move(b+".part",b);}}}
 public void Run(string from){live=from??"";var need=Need();var mine=Mine();Total=need.Count;Done=0;
  // finished files must not count as a source for others before all is done, so big ones go first and every file is checked on its own
  Parallel.ForEach(need.OrderByDescending(x=>x.Size),new ParallelOptions{MaxDegreeOfParallelism=Math.Max(1,Math.Min(4,Environment.ProcessorCount-1))},f=>{Now=Path.GetFileName(f.Path);var d=G(f);var tmp=d+".sdnew";try{Directory.CreateDirectory(Path.GetDirectoryName(d));if(Make(f,tmp)){Keep(f);Put(tmp,d);lock(gate){mine[f.Path]=new FileInfo(d).Length;lock(stale)stale.Remove(f.Path);Made++;}}else lock(gate)Missing.Add(f.Path);}finally{if(File.Exists(tmp))File.Delete(tmp);Interlocked.Increment(ref done2);Done=done2;}});
  foreach(var f in Files.Where(x=>!x.List)){var i=new FileInfo(G(f));if(i.Exists&&i.Length==f.Size)mine[f.Path]=i.Length;}Keepers=mine;}
 Dictionary<string,long> Keepers;public void Finish(){Write(Keepers,Need().Count==0?Sum:"");}
 int done2;
 void Write(Dictionary<string,long> mine,string sum){File.WriteAllLines(State,new[]{"Silver Daggers new graphics. Written by the launcher, please keep.","recipe\t"+sum}.Concat(mine.OrderBy(x=>x.Key).Select(x=>"made\t"+x.Key+"\t"+x.Value)));}
 public void Lists(){foreach(var f in Files.Where(x=>x.List)){var d=G(f);var cur=File.Exists(d)?File.ReadAllText(d,L):"";var t=Merge(cur,L.GetString(f.Data),f.Path.EndsWith(".ini",StringComparison.OrdinalIgnoreCase));if(ReferenceEquals(t,cur)||t==cur)continue;Keep(f);File.WriteAllText(d+".sdnew",t,L);Put(d+".sdnew",d);}}
 public static bool IsLive(string p){try{if(string.IsNullOrEmpty(p))return false;var e=Path.Combine(p,"eqgame.exe");if(!File.Exists(e)||!File.Exists(Path.Combine(p,"genericplate_v2.eqg")))return false;using(var f=new FileStream(e,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete)){var b=new byte[4096];int n=f.Read(b,0,4096),q=BitConverter.ToInt32(b,60);return q>0&&q+6<n&&BitConverter.ToUInt16(b,q+4)==0x8664;}}catch(Exception){return false;}}
}
'@

function Find-LiveEQ {
    $c = New-Object Collections.Generic.List[string]
    $own = Join-Path $Game 'live-folder.txt'
    if (Test-Path -LiteralPath $own) { $c.Add(((Get-Content -LiteralPath $own -TotalCount 1) -replace '"', '').Trim()) }
    if ($NoSearch) { foreach ($p in $c) { if ([SdGraphics]::IsLive($p)) { return $p } }; return '' }
    foreach ($r in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall') {
        foreach ($k in 'Steam App 205710', 'DGC-EverQuest', 'SOE-EverQuest') {
            $v = Get-ItemProperty -LiteralPath "$r\$k" -ErrorAction SilentlyContinue
            if (-not $v) { continue }
            if ($v.InstallLocation) { $c.Add($v.InstallLocation) }
            foreach ($x in $v.DisplayIcon, $v.UninstallString) { if ($x -match '^"?([A-Za-z]:\\[^"]+)\\[^\\"]+\.(ico|exe)') { $c.Add($Matches[1]) } }
        }
    }
    $steam = @((Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath, (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath) | Where-Object { $_ }
    $libs = @($steam)
    foreach ($s in $steam) { $f = "$s\steamapps\libraryfolders.vdf"; if (Test-Path -LiteralPath $f) { foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f), '"path"\s+"([^"]+)"')) { $libs += $m.Groups[1].Value -replace '\\\\', '\' } } }
    $drives = [IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady } | ForEach-Object { $_.Name.TrimEnd('\') }
    foreach ($d in $drives) { $libs += "$d\SteamLibrary", "$d\Steam", "$d\Games\Steam", "$d\Program Files (x86)\Steam"; $c.Add("$d\Users\Public\Daybreak Game Company\Installed Games\EverQuest"); $c.Add("$d\Users\Public\Sony Online Entertainment\Installed Games\EverQuest"); $c.Add("$d\EverQuest"); $c.Add("$d\Games\EverQuest") }
    foreach ($l in $libs) { $c.Add("$l\steamapps\common\Everquest F2P"); $c.Add("$l\steamapps\common\EverQuest") }
    foreach ($p in $c) { if ([SdGraphics]::IsLive($p)) { return ($p -replace '/', '\').TrimEnd('\') } }
    return ''
}
function Test-GameOpen { foreach ($p in Get-Process eqgame -ErrorAction SilentlyContinue) { try { if ((Split-Path $p.Path -Parent).TrimEnd('\') -eq $Game.TrimEnd('\')) { return $true } } catch {} }; return $false }

$g = New-Object SdGraphics $Game, $dat
if (Test-Path -LiteralPath $state) { Write-Host 'Checking the new graphics...' }
$g.Check()
$need = $g.NeedCount()
$all = @($g.Files | Where-Object { $_.Kind -lt 2 }).Count
if (Test-GameOpen) {
    # a second copy of the game is being started: files in use can't be replaced now
    if ($need -le 30) { return $true }
    Write-Host 'The new graphics are missing. Close every EverQuest window, then start again.' -ForegroundColor Yellow; return $false
}
if ($need) {
    if (-not $Live) { $Live = Find-LiveEQ }
    if (-not $Live -and $need -gt 30) {
        Write-Host ''
        Write-Host 'You need the new graphics to play on Silver Daggers.' -ForegroundColor Yellow
        Write-Host 'Do ONE of these, then start again:'
        Write-Host '  1. Run the "Silver Daggers Graphics Pack" installer.'
        Write-Host '  2. Install the normal live EverQuest (free, on Steam or everquest.com) on this PC. Everything is made from it by itself.'
        Write-Host 'If live EverQuest is installed but was not found, make a text file named live-folder.txt in this folder with its location in it:'
        Write-Host "  $Game"
        return $false
    }
    $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Game))).AvailableFreeSpace
    if ($free -lt $g.NeedBytes() + 500MB) { Write-Host ("Not enough room for the new graphics. About {0:N1} GB free space is needed." -f (($g.NeedBytes() + 500MB) / 1GB)) -ForegroundColor Yellow; return ($need -le 30) }
    if ($Live) { Write-Host "Making the new armor, weapons and monsters from your live EverQuest in $Live" -ForegroundColor Cyan; Write-Host 'This happens once and takes a few minutes. Live EverQuest is not changed.' }
}
$ps = [PowerShell]::Create().AddScript({ param($o, $l) $o.Run($l) }).AddArgument($g).AddArgument($Live)
$h = $ps.BeginInvoke()
while (-not $h.IsCompleted) { if ($g.Total -gt 20) { Write-Host ("`r  {0}%  " -f [int](100 * $g.Done / $g.Total)) -NoNewline }; Start-Sleep -Milliseconds 400 }
if ($g.Total -gt 20) { Write-Host "`r  100%  " }
$bad = $null; try { [void]$ps.EndInvoke($h) } catch { $bad = $_.Exception.GetBaseException().Message }
if ($bad) { Write-Host "Could not make the new graphics: $bad" -ForegroundColor Yellow }
$left = $g.NeedCount()
if ($left -gt 30) {
    Write-Host "$left of $all graphics files are still missing, so the game can't start yet." -ForegroundColor Yellow
    Write-Host 'Update your live EverQuest and start again, or run the "Silver Daggers Graphics Pack" installer.'
    return $false
}
$g.Lists()
$g.Finish()
if ($left) { Write-Host "$left new looks could not be made (your live EverQuest has a different version of them). You can still play." -ForegroundColor Yellow }
elseif ($g.Made) { Write-Host 'The new graphics are ready.' -ForegroundColor Green }
return $true
