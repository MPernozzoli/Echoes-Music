import math, os, struct, subprocess, sys, wave, array, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

R = "/Users/mpernozzoli/Documents/Unreal Projects/siti/echoes-music-for-the-soul"
S = "/private/tmp/claude-501/s/429481571495/scratchpad"
W, H, FPS = 1080, 1920, 30
GROUND_D, INK_D, INK2_D, GLOW_D = (20,26,51), (238,240,246), (182,189,211), (255,154,112)
GROUND_L, INK_L, INK2_L, GLOW_L = (232,235,240), (23,28,48), (71,78,101), (168,58,44)

LANG = sys.argv[1] if len(sys.argv) > 1 else "it"
L = {
 "it": dict(open=["Che momento","è?"], photo=["Una sera","così."], say="Dillo a parole tue.",
   phrase="Qualcosa come Dreams\ndei Fleetwood Mac,\nma più lento", wait="Cerco la tua.", result="refinement",
   r=(["Arriva la","musica giusta."],"Canzoni vere, da Apple Music."),
   p=(["È questo?","Diglielo."],"Ascolta, e tieni quelle che contano."),
   s=(["Senza","parole?"],"Tocca «Sorprendimi»."),
   tag="La colonna sonora del momento.", priv="Nessun account. Niente pubblicità."),
 "en": dict(open=["What kind of","moment is it?"], photo=["An evening","like this."], say="Say it your way.",
   phrase="Something like\nHarvest Moon\nby Neil Young", wait="Looking for yours.", result="result",
   r=(["In comes","the right music."],"Real songs, from Apple Music."),
   p=(["Is this it?","Say so."],"Listen, and keep the ones that matter."),
   s=(["No","words?"],"Tap “Surprise me”."),
   tag="A soundtrack for your moment.", priv="No account. No ads."),
}[LANG]

def disp(size, name="Bold"):
    f = ImageFont.truetype(R+"/Echoes Music/Echoes Music/Fonts/BricolageGrotesque-Variable.ttf", size)
    f.set_variation_by_name(name); return f
def text_f(size): return ImageFont.truetype("/System/Library/Fonts/SFNS.ttf", size)

def clamp(x): return max(0.0, min(1.0, x))
def ease(x): x = clamp(x); return 1-(1-x)**3

def fade(layer, a):
    if a >= 1: return layer
    l = layer.copy(); l.putalpha(l.getchannel("A").point(lambda v: int(v*clamp(a)))); return l

def line_img(s, font, color):
    asc, desc = font.getmetrics()
    w = int(font.getlength(s))+8
    im = Image.new("RGBA", (w, asc+desc), color+(0,))
    ImageDraw.Draw(im).text((2,0), s, font=font, fill=color+(255,))
    return im

def headline(canvas, lines, y, t, color, glow, size=108, x=80, echo=True):
    """large words; the last line repeats beneath itself, flatter and fainter"""
    f = disp(size); lh = int(size*1.0)
    for i, s in enumerate(lines):
        p = ease((t - i*0.12)/0.45)
        if p > 0:
            canvas.alpha_composite(fade(line_img(s, f, color), p), (x, int(y+i*lh+(1-p)*40)))
    if not echo: return
    last = line_img(lines[-1], f, glow)
    bbox = last.getbbox(); last = last.crop((0, bbox[1], last.width, bbox[3]))
    yy = y + (len(lines)-1)*lh + int(size*1.19)
    for k,(sq,al) in enumerate([(0.62,0.55),(0.40,0.30),(0.26,0.14)]):
        p = ease((t - 0.45 - k*0.14)/0.35)
        h = max(1,int(last.height*sq))
        if p > 0:
            canvas.alpha_composite(fade(last.resize((last.width, h)), al*p), (x, yy))
        yy += h + 6

def body(canvas, s, y, t, color, size=44, x=80):
    p = ease(t/0.45)
    if p <= 0: return
    f = text_f(size)
    for i, l in enumerate(s.split("\n")):
        canvas.alpha_composite(fade(line_img(l, f, color), p), (x, int(y+i*size*1.35+(1-p)*24)))

def rounded(im, r):
    m = Image.new("L", (im.width*3, im.height*3), 0)
    ImageDraw.Draw(m).rounded_rectangle((0,0,m.width-1,m.height-1), r*3, fill=255)
    im = im.convert("RGBA"); im.putalpha(m.resize(im.size, Image.LANCZOS)); return im

def phone(screen, width):
    sc = screen.convert("RGB").resize((width, int(width*screen.height/screen.width)), Image.LANCZOS)
    b = 16; rad = int(width*0.135)
    fr = Image.new("RGBA", (sc.width+b*2, sc.height+b*2), (0,0,0,0))
    ImageDraw.Draw(fr).rounded_rectangle((0,0,fr.width-1,fr.height-1), rad+b, fill=(8,10,18,255), outline=(70,78,110,255), width=3)
    fr.alpha_composite(rounded(sc, rad), (b,b))
    iw, ih = int(width*0.30), int(width*0.088)
    ImageDraw.Draw(fr).rounded_rectangle(((fr.width-iw)//2, b+int(width*0.028), (fr.width+iw)//2, b+int(width*0.028)+ih), ih//2, fill=(0,0,0,255))
    pad = 90
    out = Image.new("RGBA", (fr.width+pad*2, fr.height+pad*2), (0,0,0,0))
    sh = Image.new("RGBA", out.size, (0,0,0,0))
    ImageDraw.Draw(sh).rounded_rectangle((pad, pad+30, pad+fr.width, pad+30+fr.height), rad+b, fill=(5,8,20,110))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(36))); out.alpha_composite(fr, (pad,pad))
    return out

def put_phone(c, ph, y, t, rise=220):
    p = ease(t/0.7)
    c.alpha_composite(fade(ph, p), ((W-ph.width)//2, int(y-90+(1-p)*rise - t*10)))

def img(p): return Image.open(R+"/"+p)
SITO = "docs/design/screens/sito/"
ph_result = phone(img(SITO+f"iphone-{LANG}-light-{L['result']}.png"), 660)
ph_player = phone(img(SITO+f"iphone-{LANG}-light-player.png"), 660)
ph_surprise = phone(img(SITO+f"iphone-{LANG}-light-surprise.png"), 660)
photo = img(SITO+"foto-tramonto.jpg").convert("RGB")
icon = rounded(img("Echoes Music/Echoes Music/Assets.xcassets/AppIcon.appiconset/Echoes.png").convert("RGB").resize((300,300), Image.LANCZOS), 68)

# the real waiting animation: galaxy, dark
wd = S+"/wait"; os.makedirs(wd, exist_ok=True)
subprocess.run(["ffmpeg","-v","error","-y","-ss","4.5","-t","5","-i",R+"/docs/design/motion/waiting-character-galaxy-dark.mp4",
                "-vf",f"fps={FPS},scale=884:1920:flags=lanczos", wd+"/%04d.png"], check=True)
wait_frames = sorted(os.listdir(wd))

def new(bg): return Image.new("RGBA", (W,H), bg+(255,))

def s_open(t):
    c = new(GROUND_D)
    headline(c, L["open"], 720, t, INK_D, GLOW_D, size=132)
    return c

def s_photo(t):
    z = 1.04 + 0.022*t
    s = max(W/photo.width, H/photo.height)*z
    im = photo.resize((int(photo.width*s), int(photo.height*s)), Image.BILINEAR)
    l, tp = (im.width-W)//2, (im.height-H)//2
    c = im.crop((l,tp,l+W,tp+H)).convert("RGBA")
    g = Image.new("L", (1,H), 0)
    for y in range(H): g.putpixel((0,y), int(190*clamp(1-y/900)))
    shade = Image.new("RGBA",(W,H),(10,12,30,0)); shade.putalpha(g.resize((W,H)))
    c.alpha_composite(shade)
    headline(c, L["photo"], 190, t-0.15, INK_D, GLOW_D, size=140)
    return c

PHRASE = L["phrase"]
def s_type(t):
    c = new(GROUND_L)
    body(c, L["say"], 420, t, INK2_L, 52)
    n = int(clamp((t-0.3)/2.0)*len(PHRASE))
    f = disp(80); d = ImageDraw.Draw(c)
    lines = PHRASE[:n].split("\n")
    for i,l in enumerate(lines): d.text((80, 640+i*90), l, font=f, fill=INK_L+(255,))
    if int(t*2.4)%2 == 0 or t < 2.3:
        x = 80+f.getlength(lines[-1])+8; y = 640+(len(lines)-1)*90
        d.rectangle((x, y+12, x+6, y+90), fill=GLOW_L+(255,))
    if n == len(PHRASE):
        last = line_img(PHRASE.split("\n")[-1], f, GLOW_L); bb = last.getbbox(); last = last.crop((0,bb[1],last.width,bb[3]))
        yy = 640+2*90+108
        for k,(sq,al) in enumerate([(0.62,0.55),(0.40,0.30),(0.26,0.14)]):
            p = ease((t-2.35-k*0.14)/0.3); h = int(last.height*sq)
            if p>0: c.alpha_composite(fade(last.resize((last.width,h)), al*p), (80,yy))
            yy += h+6
    return c

def s_wait(t):
    fr = Image.open(wd+"/"+wait_frames[min(len(wait_frames)-1, int(t*FPS))]).convert("RGB")
    bg = fr.getpixel((10,1000))
    c = Image.new("RGBA",(W,H),bg+(255,))
    # keep only the liquid from the recording; the words are set again for the video
    liq = fr.crop((0,790,884,1640)).resize((1080,1039), Image.LANCZOS).convert("RGBA")
    m = Image.new("L", liq.size, 0)
    ImageDraw.Draw(m).rectangle((50,50,liq.width-50,liq.height-50), fill=255)
    liq.putalpha(m.filter(ImageFilter.GaussianBlur(30)))
    c.alpha_composite(liq, (0, 640))
    headline(c, [L["wait"]], 230, t, INK_D, GLOW_D, size=min(120, int(120*920/disp(120).getlength(L["wait"]))))
    return c

def screen_scene(t, ph, lines, sub, dark=False):
    bg, ink, ink2, glow = (GROUND_D,INK_D,INK2_D,GLOW_D) if dark else (GROUND_L,INK_L,INK2_L,GLOW_L)
    c = new(bg)
    put_phone(c, ph, 660, t)
    headline(c, lines, 150, t, ink, glow, size=104)
    body(c, sub, 150+len(lines)*104+170, t-0.5, ink2)
    return c

def s_result(t): return screen_scene(t, ph_result, *L["r"])
def s_player(t): return screen_scene(t, ph_player, *L["p"])
def s_surprise(t): return screen_scene(t, ph_surprise, *L["s"], dark=True)

def center(c, s, font, y, color, p, dy=30):
    if p<=0: return
    l = line_img(s, font, color)
    c.alpha_composite(fade(l,p), ((W-l.width)//2, int(y+(1-p)*dy)))

def s_end(t):
    c = new(GROUND_D)
    p = ease(t/0.6)
    c.alpha_composite(fade(icon,p), ((W-300)//2, int(520+(1-p)*40)))
    center(c, "Echoes Music", disp(118), 900, INK_D, ease((t-0.25)/0.5))
    center(c, L["tag"], text_f(48), 1070, INK2_D, ease((t-0.6)/0.5))
    center(c, L["priv"], text_f(40), 1500, INK2_D, ease((t-1.1)/0.5))
    center(c, "echoesmusic.it", disp(58), 1590, GLOW_D, ease((t-1.3)/0.5))
    return c

SCENES = [(s_open,2.6),(s_photo,2.8),(s_type,4.0),(s_wait,3.6),(s_result,3.4),(s_player,3.2),(s_surprise,3.0),(s_end,4.0)]
starts = []; acc = 0
for _,d in SCENES: starts.append(acc); acc += d
TOTAL = acc; XF = 0.3

def frame(t):
    i = max(k for k,s in enumerate(starts) if s <= t)
    c = SCENES[i][0](t-starts[i])
    if i > 0 and t-starts[i] < XF:
        prev = SCENES[i-1][0](t-starts[i-1])
        c = Image.blend(prev, c, ease((t-starts[i])/XF))
    if t > TOTAL-0.4: c = Image.blend(c, new((0,0,0)), clamp((t-(TOTAL-0.4))/0.4))
    return c.convert("RGB")

# original soundtrack: a soft pad plus one plucked note that echoes, synthesised here
def audio(path):
    sr = 32000; n = int(TOTAL*sr); buf = [0.0]*n
    chords = [[57,60,64,71],[53,57,60,64],[48,55,64,67],[55,59,62,69]]
    hz = lambda m: 440*2**((m-69)/12)
    step = 3.4
    for k in range(int(TOTAL/step)+1):
        for m in chords[k%4]:
            f = hz(m); a = int(k*step*sr); L = int((step+1.2)*sr)
            w1, w2 = 2*math.pi*f/sr, 2*math.pi*f*1.004/sr
            for j in range(min(L, n-a)):
                x = j/sr
                env = min(1, x/1.1)*min(1, max(0,(step+1.2-x)/1.2))
                buf[a+j] += 0.045*env*(math.sin(w1*j)+0.7*math.sin(w2*j)+0.12*math.sin(2*w1*j))
    def pluck(at, m, g):
        for e in range(5):                      # the echo
            a = int((at+e*0.34)*sr); f = hz(m); w = 2*math.pi*f/sr
            for j in range(min(int(1.1*sr), n-a)):
                x = j/sr
                buf[a+j] += g*(0.55**e)*math.exp(-4.2*x)*min(1,x/0.005)*(math.sin(w*j)+0.25*math.sin(2*w*j))
    for k,m in enumerate([76,72,79,74,76,81,74,84]):
        pluck(starts[k]+0.1, m, 0.17)
    peak = max(abs(v) for v in buf)
    out = array.array("h", (int(v/peak*0.7*32767*min(1,i/(0.3*sr))*min(1,(n-i)/(1.8*sr))) for i,v in enumerate(buf)))
    with wave.open(path,"wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(out.tobytes())

if __name__ == "__main__":
    out = R+"/docs/video/echoes-spot-%s.mp4" % LANG; os.makedirs(os.path.dirname(out), exist_ok=True)
    audio(S+"/pad.wav")
    p = subprocess.Popen(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(FPS),"-i","-",
        "-i",S+"/pad.wav","-c:v","libx264","-preset","medium","-crf","19","-pix_fmt","yuv420p","-c:a","aac","-b:a","160k",
        "-af","loudnorm=I=-16:TP=-1.5","-ar","48000","-movflags","+faststart","-shortest",out], stdin=subprocess.PIPE)
    for i in range(int(TOTAL*FPS)): p.stdin.write(frame(i/FPS).tobytes())
    p.stdin.close(); assert p.wait()==0
    print(out, TOTAL)
