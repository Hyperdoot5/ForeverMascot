using System;
using System.IO;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal static class Importer {
    const long Limit = 16 * 1024 * 1024;
    const int Canvas = 256, MaxSide = 4096, MaxPixels = 16 * 1024 * 1024;
    const string Marker = "## X-ForeverMascot-Custom-Pack: 1";
    static readonly Encoding Utf8 = new UTF8Encoding(false);
    static bool ValidId(string s) { return s != null && Regex.IsMatch(s, @"\A[a-z0-9][a-z0-9_]{0,23}\z"); }
    static bool ValidLabel(string s) { return s != null && Regex.IsMatch(s, @"\A[A-Za-z0-9][A-Za-z0-9 _-]{0,31}\z"); }
    static int BE(byte[] b, int i) { return (b[i]<<24)|(b[i+1]<<16)|(b[i+2]<<8)|b[i+3]; }
    static bool Reparse(string p) { return (File.GetAttributes(p) & FileAttributes.ReparsePoint) != 0; }
    static void Require(bool yes, string why) { if (!yes) throw new InvalidOperationException(why); }
    static string Root(string path) {
        Require(!String.IsNullOrWhiteSpace(path), "Choose the WoW Forever Interface\\AddOns folder.");
        string root = Path.GetFullPath(path).TrimEnd(Path.DirectorySeparatorChar,Path.AltDirectorySeparatorChar);
        Require(!root.StartsWith(@"\\") && Directory.Exists(root), "Choose an existing local folder.");
        Require(String.Equals(Path.GetFileName(root),"AddOns",StringComparison.OrdinalIgnoreCase)
            && String.Equals(Path.GetFileName(Path.GetDirectoryName(root)),"Interface",StringComparison.OrdinalIgnoreCase)
            && File.Exists(Path.Combine(root,"ForeverMascot","ForeverMascot.toc")),
            "Choose the Interface\\AddOns folder that already contains Forever Mascot.");
        return root;
    }
    static string Child(string root,string name) {
        string path=Path.GetFullPath(Path.Combine(root,name));
        Require(String.Equals(Path.GetDirectoryName(path),root,StringComparison.OrdinalIgnoreCase),"Unsafe destination.");
        return path;
    }
    static Bitmap ConvertPNG(string path) {
        Require(!String.IsNullOrWhiteSpace(path) && String.Equals(Path.GetExtension(path),".png",StringComparison.OrdinalIgnoreCase),
            "Choose a PNG file.");
        string full=Path.GetFullPath(path);
        Require(File.Exists(full) && !Reparse(full),"Select an existing regular PNG file.");
        using (FileStream f=new FileStream(full,FileMode.Open,FileAccess.Read,FileShare.Read)) {
            Require(f.Length>=33 && f.Length<=Limit,"PNG must be at most 16 MiB.");
            byte[] h=new byte[24]; Require(f.Read(h,0,h.Length)==h.Length,"Invalid PNG header.");
            byte[] sig={137,80,78,71,13,10,26,10};
            for(int i=0;i<8;i++) Require(h[i]==sig[i],"Only real PNG files are accepted.");
            Require(BE(h,8)==13 && h[12]==73 && h[13]==72 && h[14]==68 && h[15]==82,"Invalid PNG IHDR.");
            int width=BE(h,16),height=BE(h,20);
            Require(width>0 && height>0 && width<=MaxSide && height<=MaxSide && (long)width*height<=MaxPixels,
                "PNG dimensions must be between 1 and 4096 pixels per side (max 16 megapixels).");
            f.Position=0;
            using(Image source=Image.FromStream(f,true,true)) {
                Require(source.RawFormat.Guid==ImageFormat.Png.Guid && source.Width==width && source.Height==height,"Invalid PNG data.");
                var output=new Bitmap(Canvas,Canvas,PixelFormat.Format32bppArgb);
                using(Graphics g=Graphics.FromImage(output)) {
                    g.Clear(Color.Transparent); g.CompositingMode=CompositingMode.SourceCopy;
                    g.InterpolationMode=InterpolationMode.HighQualityBicubic;g.PixelOffsetMode=PixelOffsetMode.HighQuality;
                    double scale=218.0/Math.Max(width,height);
                    int w=Math.Max(1,(int)Math.Round(width*scale)), ht=Math.Max(1,(int)Math.Round(height*scale));
                    g.DrawImage(source,new Rectangle((Canvas-w)/2,235-ht,w,ht),0,0,width,height,GraphicsUnit.Pixel);
                }
                return output;
            }
        }
    }
    static void WriteTGA(Bitmap bitmap,string output) {
        using(var f=new FileStream(output,FileMode.CreateNew,FileAccess.Write,FileShare.None))
        using(var writer=new BinaryWriter(f)) {
            byte[] header={0,0,2,0,0,0,0,0,0,0,0,0,0,1,0,1,32,0x28};
            writer.Write(header);
            for(int y=0;y<Canvas;y++) for(int x=0;x<Canvas;x++) {
                Color c=bitmap.GetPixel(x,y);writer.Write(c.B);writer.Write(c.G);writer.Write(c.R);writer.Write(c.A);
            }
        }
    }
    static void TextNew(string path,string value) {
        using(var f=new FileStream(path,FileMode.CreateNew,FileAccess.Write,FileShare.None))
        using(var w=new StreamWriter(f,Utf8)) w.Write(value);
    }
    static string PackName(string id) { return "ForeverMascot_Custom_"+id; }
    static bool VerifyOwned(string path,string id) {
        if (!Directory.Exists(path) || Reparse(path) || Directory.GetDirectories(path).Length!=0) return false;
        string[] files=Directory.GetFiles(path); if(files.Length!=3) return false;
        string toc=Path.Combine(path,PackName(id)+".toc"), lua=Path.Combine(path,"Pack.lua"), tga=Path.Combine(path,"mascot.tga");
        if(!File.Exists(toc)||!File.Exists(lua)||!File.Exists(tga)||Reparse(toc)||Reparse(lua)||Reparse(tga)) return false;
        if(new FileInfo(toc).Length>2048 || new FileInfo(lua).Length>2048) return false;
        return File.ReadAllText(toc).Contains(Marker) && File.ReadAllText(lua).Contains("ForeverMascot_RegisterCustomSprite(\""+id+"\",");
    }
    static string Install(string png,string rootPath,string id,string label,bool replace,out string backup) {
        backup=null;
        Require(ValidId(id),"Pack ID: use 1–24 lowercase letters, numbers or underscores; start with a letter or number.");
        Require(ValidLabel(label),"Label: use 1–32 letters, numbers, spaces, hyphens or underscores.");
        string root=Root(rootPath), name=PackName(id), target=Child(root,name);
        Require(!File.Exists(target),"A file already exists at that pack location.");
        bool exists=Directory.Exists(target);
        if(exists) {
            Require(VerifyOwned(target,id),"Existing folder is not an intact importer-created pack; no changes made.");
            Require(replace,"Replacement not approved; existing pack unchanged.");
        }
        using(Bitmap converted=ConvertPNG(png)) {
            string stage=Child(root,"."+name+".stage-"+Guid.NewGuid().ToString("N"));
            Require(!Directory.Exists(stage)&&!File.Exists(stage),"Staging collision.");
            Directory.CreateDirectory(stage);
            WriteTGA(converted,Path.Combine(stage,"mascot.tga"));
            TextNew(Path.Combine(stage,name+".toc"),"## Interface: 16001\r\n## Title: Forever Mascot - "+label+
                "\r\n## Notes: Personal mascot art pack\r\n## Dependencies: ForeverMascot\r\n"+Marker+"\r\nPack.lua\r\n");
            TextNew(Path.Combine(stage,"Pack.lua"),"-- Generated local data registration only.\nForeverMascot_RegisterCustomSprite(\""+id+"\", \""+label+"\")\n");
            Require(VerifyOwned(stage,id),"Staged pack failed validation.");
            if(exists) {
                Require(VerifyOwned(target,id),"Existing pack changed; replacement cancelled.");
                backup=Child(root,"."+name+".backup-"+Guid.NewGuid().ToString("N"));
                Directory.Move(target,backup);
            }
            try { Directory.Move(stage,target); }
            catch { if(backup!=null&&!Directory.Exists(target)&&Directory.Exists(backup)) Directory.Move(backup,target);throw; }
        }
        return target;
    }
    static void Assert(bool value,string label) { if(!value)throw new Exception("Test failed: "+label); }
    static void Deny(Action a,string label) { try { a(); } catch { return; } throw new Exception("Expected rejection: "+label); }
    static void SelfTest(string root) {
        Require(!Directory.Exists(root)&&!File.Exists(root),"Self-test folder already exists.");
        Directory.CreateDirectory(root);
        string addons=Path.Combine(root,"Interface","AddOns");Directory.CreateDirectory(Path.Combine(addons,"ForeverMascot"));
        TextNew(Path.Combine(addons,"ForeverMascot","ForeverMascot.toc"),"fixture");
        string png=Path.Combine(root,"test.png");
        using(var b=new Bitmap(32,16,PixelFormat.Format32bppArgb)) {
            using(var g=Graphics.FromImage(b)) {g.Clear(Color.Transparent);g.FillRectangle(Brushes.Orange,4,4,24,8);}
            b.Save(png,ImageFormat.Png);
        }
        string backup,target=Install(png,addons,"test123","Test mascot",false,out backup);
        Assert(backup==null&&VerifyOwned(target,"test123"),"new pack");
        var raw=File.ReadAllBytes(Path.Combine(target,"mascot.tga"));
        Assert(raw.Length==262162&&raw[2]==2&&raw[12]==0&&raw[13]==1&&raw[14]==0&&raw[15]==1&&raw[16]==32&&raw[17]==0x28,"TGA header");
        Assert(raw[21]==0,"transparent corner");
        bool visible=false; for(int i=21;i<raw.Length;i+=4) if(raw[i]>200)visible=true;Assert(visible,"opaque sprite pixels");
        Deny(()=>{string b;Install(png,addons,"test123","Replacement",false,out b);},"replace requires confirmation");
        Assert(File.ReadAllText(Path.Combine(target,"Pack.lua")).Contains("Test mascot"),"old pack preserved");
        string updated=Install(png,addons,"test123","Replacement",true,out backup);
        Assert(updated==target&&Directory.Exists(backup)&&File.ReadAllText(Path.Combine(backup,"Pack.lua")).Contains("Test mascot"),"unique backup");
        Deny(()=>{string b;Install(png,addons,"../bad","Good",false,out b);},"unsafe slug");
        Deny(()=>{string b;Install(png,addons,"valid","bad\"; code",false,out b);},"unsafe title");
        Deny(()=>{string b;Install(png,root,"valid","Good",false,out b);},"wrong output");
        string fake=Path.Combine(root,"fake.png");TextNew(fake,"not a valid PNG");
        Deny(()=>{string b;Install(fake,addons,"fake","Fake",false,out b);},"invalid image");
        string oversized=Path.Combine(root,"large.png");byte[] bad=new byte[33];
        Array.Copy(new byte[]{137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,32,0,0,0,0,16},bad,24);File.WriteAllBytes(oversized,bad);
        Deny(()=>{string b;Install(oversized,addons,"large","Large",false,out b);},"excessive dimensions");
        TextNew(Path.Combine(target,"unrelated.txt"),"keep");
        Deny(()=>{string b;Install(png,addons,"test123","Replacement",true,out b);},"foreign file");
        Assert(File.ReadAllText(Path.Combine(target,"unrelated.txt"))=="keep","unrelated file preserved");
        TextNew(Path.Combine(root,"PASS.txt"),"PASS: new pack, raw RGBA TGA dimensions and alpha, no unapproved replacement, confirmed backup, traversal/label rejection, invalid folder/PNG/oversized dimensions rejection, unrelated files preserved.\r\n");
    }
    [STAThread] static int Main(string[] args) {
        if(args.Length==2&&args[0]=="--self-test") {
            try {SelfTest(Path.GetFullPath(args[1]));return 0;}catch(Exception e) {
                try {File.WriteAllText(Path.Combine(Path.GetFullPath(args[1]),"FAIL.txt"),e.ToString());}catch{}return 1;}
        }
        if(args.Length!=0)return 2;
        Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);
        var window=new Form {Text="Forever Mascot Importer",ClientSize=new Size(710,350),StartPosition=FormStartPosition.CenterScreen,
            FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,Font=new Font("Segoe UI",10),AutoScaleMode=AutoScaleMode.Dpi};
        var title=new Label {Text="Create your own Forever Mascot",Font=new Font("Segoe UI",17,FontStyle.Bold),AutoSize=true,Location=new Point(20,14)};
        window.Controls.Add(title);window.Controls.Add(new Label {Text="Your PNG stays local. This makes a separate addon pack, not a change to Forever Mascot.",AutoSize=true,Location=new Point(20,48)});
        var pngBox=new TextBox{Location=new Point(20,103),Size=new Size(560,26),ReadOnly=true};
        var folderBox=new TextBox{Location=new Point(20,165),Size=new Size(560,26),ReadOnly=true};
        var idBox=new TextBox{Location=new Point(20,226),Size=new Size(250,26),MaxLength=24};
        var labelBox=new TextBox{Location=new Point(295,226),Size=new Size(285,26),MaxLength=32};
        window.Controls.Add(new Label{Text="1. Choose your personal PNG (transparent preferred, up to 16 MiB)",Location=new Point(20,80),AutoSize=true});
        window.Controls.Add(new Label{Text="2. Choose the WoW Forever Interface\\AddOns folder",Location=new Point(20,142),AutoSize=true});
        window.Controls.Add(new Label{Text="3. Unique pack ID (lowercase)",Location=new Point(20,204),AutoSize=true});
        window.Controls.Add(new Label{Text="4. Label shown in the game",Location=new Point(295,204),AutoSize=true});
        window.Controls.AddRange(new Control[]{pngBox,folderBox,idBox,labelBox});
        var choosePNG=new Button{Text="Browse...",Location=new Point(596,101),Size=new Size(95,30)};
        choosePNG.Click+=(sender,e)=>{using(var dialog=new OpenFileDialog{Filter="PNG images (*.png)|*.png",CheckFileExists=true,Multiselect=false})
            if(dialog.ShowDialog(window)==DialogResult.OK)pngBox.Text=dialog.FileName;};
        var chooseFolder=new Button{Text="Browse...",Location=new Point(596,163),Size=new Size(95,30)};
        chooseFolder.Click+=(sender,e)=>{using(var dialog=new FolderBrowserDialog{Description="Choose the WoW Forever Interface\\AddOns folder",ShowNewFolderButton=false})
            if(dialog.ShowDialog(window)==DialogResult.OK)folderBox.Text=dialog.SelectedPath;};
        var install=new Button{Text="Create mascot pack",Location=new Point(20,278),Size=new Size(178,40)};
        var status=new Label{Text="Restart WoW after creating the pack, then enable it in AddOns.",Location=new Point(210,278),Size=new Size(480,54)};
        install.Click+=(sender,e)=>{
            try {
                string root=Root(folderBox.Text),id=idBox.Text.Trim(),label=labelBox.Text.Trim();
                Require(ValidId(id)&&ValidLabel(label),"Use the allowed pack ID and label characters.");
                string target=Child(root,PackName(id));
                bool exists=Directory.Exists(target),replace=false;
                if(exists) replace=MessageBox.Show(window,"Replace this existing personal pack? A separate local backup will be kept.\n\n"+target,
                    "Confirm replacement",MessageBoxButtons.YesNo,MessageBoxIcon.Warning,MessageBoxDefaultButton.Button2)==DialogResult.Yes;
                if(exists&&!replace){status.Text="Cancelled. Existing pack unchanged.";return;}
                string backup;string result=Install(pngBox.Text,root,id,label,replace,out backup);
                status.Text="Created "+PackName(id)+". Restart WoW and select it under Custom Mascots.";
                MessageBox.Show(window,"Pack created:\n"+result+(backup!=null?"\n\nOriginal backup:\n"+backup:"")+
                    "\n\nRestart WoW, enable the pack, then open /mascot.","Done",MessageBoxButtons.OK,MessageBoxIcon.Information);
            } catch(Exception ex) {status.Text="No completed pack. Check the message.";MessageBox.Show(window,ex.Message,"Could not create pack",MessageBoxButtons.OK,MessageBoxIcon.Warning);}
        };
        window.Controls.AddRange(new Control[]{choosePNG,chooseFolder,install,status});
        Application.Run(window);return 0;
    }
}
