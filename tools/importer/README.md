# Forever Mascot Importer (optional Windows tool)

This source archive does not contain an executable. Compile the included C# source with the Windows .NET Framework C# compiler from this directory, if available:
```powershell
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /target:winexe /out:ForeverMascotImporter.exe /r:System.Windows.Forms.dll /r:System.Drawing.dll ForeverMascotImporter.cs
```
Run only your own verified build; the addon itself works without this optional tool.
1. Exit WoW completely. Build the importer from source, then double-click ForeverMascotImporter.exe.
2. Choose your own PNG and the actual WoW Forever Interface/AddOns folder containing ForeverMascot.
3. Enter a unique lowercase pack ID (1-24 letters/numbers/underscores) and a display label (1-32 letters/numbers/spaces/hyphens/underscores). Use the same ID only when intentionally replacing a pack.
4. Click Create mascot pack. Existing genuine importer packs are replaced only after a separate Yes confirmation and backed up under a uniquely named dot-prefixed folder in AddOns. Unknown folders are refused.
5. Restart WoW, enable the dependent Forever Mascot personal pack in AddOns, and choose it in /mascot > Mascot or the right-click Custom Mascots collection. It is local-only. Save your own originals separately.
No network usage, paid services, installation wizard, or Python required. Windows .NET Framework is built in. A locally compiled EXE is unsigned; Windows may display a trust warning. Only run your own verified local build. Do not bypass security warnings on unknown files.
The tool reads only the PNG you choose; verifies PNG magic, dimensions (1–4096 pixels per side; max 16 MP) and 16 MiB size; preserves transparency and writes a 256x256 raw RGBA-compatible TGA with margin. It never changes the base addon or SavedVariables. No game is launched. Static art only.
If the pack is missing, the addon shows Nib but keeps your saved selection. Reinstall the same pack ID to restore it. For replacing a pack, close WoW first and retain the backup.
