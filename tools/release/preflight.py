"""Build and verify a local runtime ZIP. No network, git writes, secrets or upload."""
from pathlib import Path
import argparse, hashlib, re, struct, zipfile
ROOT=Path(__file__).resolve().parents[2]
NAME="ForeverMascot"
def check(ok,msg):
    if not ok: raise ValueError(msg)
def package(tag,output):
    toc_file=ROOT/(NAME+".toc")
    toc=toc_file.read_text(encoding="utf-8")
    meta=dict(re.findall(r"^##\s*([^:]+):\s*(.*?)\s*$",toc,re.M))
    version=meta.get("Version","")
    check(not toc_file.read_bytes().startswith(b"\xef\xbb\xbf"),"TOC BOM")
    check(meta.get("Interface")=="16001" and meta.get("Title")=="Forever Mascot","Wrong game/interface")
    check(meta.get("SavedVariables")=="ForeverMascotDB","Unexpected saved-variable name")
    check(re.fullmatch(r"v\d+\.\d+\.\d+(?:-(?:alpha|beta)\d*)?",tag) is not None and tag=="v"+version,"Candidate tag must match TOC version")
    check(f"## [{version}]" in (ROOT/"CHANGELOG.md").read_text(encoding="utf-8"),"Matching changelog missing")
    check(meta.get("IconTexture")==r"Interface\AddOns\ForeverMascot\media\icon.tga","Wrong icon")
    cf=meta.get("X-Curse-Project-ID")
    check(not cf or cf.isdecimal() and int(cf)>0,"Invalid CurseForge ID")
    pkg=(ROOT/".pkgmeta").read_text(encoding="utf-8")
    ignored=set(re.findall(r"^  - (.+)$",pkg,re.M))
    required={"tools",".github","CLAUDE.md","AGENTS.md","HANDOFF.md","RELEASE_CHECKLIST.md","SavedVariables",".env",".pkgmeta"}
    check("package-as: ForeverMascot" in pkg.splitlines() and required<=ignored and "media" not in ignored,"Incorrect package metadata")
    check("manual-changelog:\n  filename: CHANGELOG.md\n  markup-type: markdown" in pkg,"Incorrect changelog metadata")
    lua=[x.strip() for x in toc.splitlines() if x.strip() and not x.lstrip().startswith("#")]
    check(lua and len(lua)==len(set(lua)) and all(re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*\.lua",x) for x in lua),"Invalid TOC files")
    check({p.name for p in ROOT.glob("*.lua")}==set(lua),"Unlisted runtime Lua")
    media=sorted((ROOT/"media").iterdir())
    check(media and all(p.is_file() and not p.is_symlink() and p.suffix==".tga" for p in media),"Unexpected media")
    check(any(p.name=="icon.tga" for p in media),"Missing icon")
    if "Collection.lua" in lua:
        required_sprites={"cinderclaw.tga","ashfang.tga","scrapwing.tga","wisp.tga","bristle.tga"}
        check(required_sprites<={p.name for p in media},"Original collection art is incomplete")
        collection=(ROOT/"Collection.lua").read_text(encoding="utf-8")
        check("local ORIGINAL_ART_READY = true" in collection,"Original collection is staged, not enabled")

    for p in media:
        b=p.read_bytes();check(len(b)>=18,f"Truncated {p.name}")
        w,h=struct.unpack_from("<HH",b,12)
        check(b[:3]==b"\x00\x00\x02" and b[16]==32 and w>0 and h>0 and len(b)==18+w*h*4,f"Invalid TGA: {p.name}")
    sounds=[]
    if "Sounds.lua" in lua:
        sound_root=ROOT/"sounds"
        check(sound_root.is_dir() and not sound_root.is_symlink(),"Missing sound folder")
        sounds=sorted(sound_root.iterdir())
        check({p.name for p in sounds}=={"pet.ogg","wake.ogg","discovery.ogg","level.ogg"},"Unexpected sound names")
        for p in sounds:
            check(p.is_file() and not p.is_symlink(),"Invalid sound member")
            b=p.read_bytes()
            check(100< len(b)<30000 and b.startswith(b"OggS") and b"\x01vorbis" in b[:2048],f"Invalid Vorbis asset {p.name}")
        check("sounds" not in ignored,"Audio assets excluded by package metadata")
    fs=[toc_file,*(ROOT/x for x in lua),*media,*sounds,ROOT/"README.md",ROOT/"CHANGELOG.md"]
    if (ROOT/"LICENSE").exists():fs.append(ROOT/"LICENSE")
    contents={}
    for p in fs:
        check(p.is_file() and not p.is_symlink(),f"Missing/symbolic runtime file: {p.name}")
        b=p.read_bytes()
        if p.suffix==".lua":check(not b.startswith(b"\xef\xbb\xbf"),f"Lua BOM: {p.name}")
        contents[f"{NAME}/{p.relative_to(ROOT).as_posix()}"]=b
    output=output.resolve()
    check(ROOT not in output.parents and output.suffix.lower()==".zip" and output.parent.is_dir(),"ZIP must be outside source in existing folder")
    check(not output.exists(),"Output exists; no overwrite")
    with zipfile.ZipFile(output,"x",compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
        for n,b in sorted(contents.items()):
            entry=zipfile.ZipInfo(n,date_time=(2000,1,1,0,0,0));entry.compress_type=zipfile.ZIP_DEFLATED
            entry.external_attr=0o100644<<16;z.writestr(entry,b)
    with zipfile.ZipFile(output) as z:
        check(z.testzip() is None and sorted(z.namelist())==sorted(contents),"ZIP integrity or file manifest mismatch")
        for n,b in contents.items():check(z.read(n)==b,f"ZIP member mismatch: {n}")
    print(f"Local archive: {output}\nVersion: {version}; tag text: {tag}; Interface: {meta['Interface']}; game: forever")
    print(f"Verified {len(contents)} files, {len(media)} TGA textures, {len(sounds)} Ogg/Vorbis SFX, {len(lua)} TOC Lua files; runtime allowlist only.")
    print("Root members:",", ".join(sorted(n for n in contents if n.count("/")==1)))
    print("ZIP bytes:",output.stat().st_size)
    print("SHA-256:",hashlib.sha256(output.read_bytes()).hexdigest())
    print("CurseForge project ID:","present (not contacted)" if cf else "not configured")
    print("License:","included" if (ROOT/"LICENSE").exists() else "not selected; private candidate only")
    print("No publication performed.")
if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag",required=True,help="Candidate tag text; does not create a tag")
    parser.add_argument("--output",required=True,type=Path)
    args=parser.parse_args();package(args.tag,args.output)
