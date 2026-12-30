"""Build four original, non-musical local UI sound effects as Ogg/Vorbis.

No recorded samples, game sounds, voice, music, external services or playback.
Re-run using Python 3 and an existing FFmpeg with libvorbis:
  python -I tools/build_sfx.py --ffmpeg /path/to/ffmpeg
Fixed-seed original synthesis; encode result may differ across FFmpeg versions.
"""
from pathlib import Path
import argparse, io, math, random, struct, subprocess, wave, hashlib

RATE=22050
ROOT=Path(__file__).resolve().parents[1]
# Durations/levels are intentional: a quiet miniature creature's bodily sounds, not a melody.
SPECS={
 "pet": (.24,.17,9131,1050,420,.61),
 "wake": (.32,.17,7723,510,1050,.74),
 "discovery": (.42,.21,1937,1500,780,.82),
 "level": (.45,.22,6197,700,430,.80),
}

def synth(name):
    duration,peak,seed,start,end,noise_mix=SPECS[name]
    rng=random.Random(seed)
    count=round(duration*RATE)
    low=slow=phase=0.0
    values=[]
    for i in range(count):
        t=i/RATE
        f=i/max(1,count-1)
        white=rng.uniform(-1,1)
        # Soft bandlimited rustle: difference of two lowpass responses.
        low+=.20*(white-low)
        slow+=.035*(white-slow)
        noise=low-slow
        # Single smooth chirp; no note sequence, chords, or musical rhythm.
        freq=start+(end-start)*(1-math.cos(math.pi*f))*.5
        phase+=2*math.pi*freq/RATE
        breath=math.sin(phase+.25*noise)
        if name=="pet":
            env=(1-math.exp(-t*120))*math.exp(-t*17)
        elif name=="wake":
            env=math.sin(math.pi*f)**1.3*(.72+.28*math.sin(2*math.pi*19*t)**2)
        elif name=="discovery":
            env=math.sin(math.pi*f)**.8*math.exp(-t*3.8)
        else:
            env=(1-math.exp(-t*90))*math.exp(-t*7.5)
        # Gentle attack/release, no clicks or DC step.
        edge=min(1,t/.009,max(0,(duration-t)/.026))
        value=(noise_mix*noise*2.4+(1-noise_mix)*breath)*env*edge
        values.append(value)
    mx=max(abs(x) for x in values) or 1
    # Fixed peak, no clipping. Edge is already faded.
    samples=[round(32767*peak*x/mx) for x in values]
    samples[-1]=0;samples[0]=0
    buf=io.BytesIO()
    with wave.open(buf,"wb") as w:
        w.setnchannels(1);w.setsampwidth(2);w.setframerate(RATE)
        w.writeframes(struct.pack("<"+"h"*len(samples),*samples))
    return buf.getvalue()

def run(ffmpeg,args,input=None):
    p=subprocess.run([ffmpeg,"-hide_banner","-loglevel","error",*args],input=input,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=True)
    return p.stdout

def audit(ffmpeg,path,name):
    raw=run(ffmpeg,["-i",str(path),"-ac","1","-ar",str(RATE),"-f","s16le","-"],None)
    assert len(raw)%2==0 and len(raw)>0
    s=struct.unpack("<"+"h"*(len(raw)//2),raw)
    seconds=len(s)/RATE
    peak=max(abs(i) for i in s)/32768
    rms=math.sqrt(sum(i*i for i in s)/len(s))/32768
    assert .15 <= seconds <= .55 and abs(seconds-SPECS[name][0])<.045,(name,seconds)
    assert .025<peak<.32 and .005<rms<.15,(name,peak,rms)
    assert all(abs(n)<32767 for n in s)
    # Vorbis padding and filter ringing remain quiet; no abrupt tail.
    assert max(abs(n) for n in s[-min(len(s),220):])/32768<.04,(name,"tail")
    data=path.read_bytes()
    assert data.startswith(b"OggS") and b"\x01vorbis" in data[:2048]
    print(f"{path.name}: {len(data)} bytes, decoded {seconds:.3f}s, peak {20*math.log10(peak):.1f} dBFS, RMS {20*math.log10(rms):.1f} dBFS, SHA256 {hashlib.sha256(data).hexdigest()}")

def main():
    p=argparse.ArgumentParser();p.add_argument("--ffmpeg",required=True);p.add_argument("--audit-only",action="store_true");a=p.parse_args()
    out=ROOT/"sounds"
    if not a.audit_only:
        out.mkdir(exist_ok=True)
        for name in SPECS:
            target=out/(name+".ogg")
            if target.exists():raise FileExistsError(target)
            run(a.ffmpeg,["-fflags","+bitexact","-i","pipe:0","-map_metadata","-1","-c:a","libvorbis","-q:a","3","-flags:a","+bitexact","-f","ogg","-n",str(target)],synth(name))
    assert {p.name for p in out.iterdir()}=={x+".ogg" for x in SPECS}
    for name in SPECS:audit(a.ffmpeg,out/(name+".ogg"),name)

if __name__=="__main__":main()
