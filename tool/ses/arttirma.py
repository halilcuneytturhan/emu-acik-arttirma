"""Açık artırma ve maç sesleri. Hepsi gerçek kayıt: kaynaklar tool/ses/KAYNAK.md.

  python3 tool/ses/arttirma.py <paketlerin klasörü>   # numpy, scipy, ffmpeg, fluidsynth + musescore-general-soundfont
"""
import sys
from lab import *
O=(sys.argv[2] if len(sys.argv)>2 else 'assets/sfx')+'/'
def ui(n,x,d,p=.7,b=.06):save(O+n+'.wav',fade(peak(pad(x,d),p),.001,b))
def mac(n,x,d,p=.8,b=.06):save(O+n+'.wav',fade(peak(pad(x,d),p),.001,b),32000)
def vur(x): # sessiz girişi at, ses dokunuşla aynı anda gelsin
    e=np.abs(x);return x[max(0,int(np.argmax(e>e.max()*.35))-130):]
# Salon
ui('coin_toss',src('e:coin-flip'),.32,.6)
ui('coin_land',src('e:coin-drop'),.36,.6)
ui('gavel',lay((vur(src('e:gavel-strike')),0,1),(lp(src('freesound/gavel-1'),2500),.01,.4)),.9,.85,.3)
ui('timer_done',src('e:bell-desk'),.9,.6,.5)
ui('turn',vur(src('e:tap-knuckle')),.18,.55)
ui('warn',lay((vur(src('e:knock-table')),0,1)),.34,.7)
ui('tick',src('e:clock-tick'),.09,.45,.03)
ui('tick_hi',rs(src('e:clock-tick'),1.25),.09,.55,.03)
# Kazanma: üç trompet, korno ve timpani; altında salonun alkışı
fan=calgi([(0,56,67,96,.16),(0,60,60,80,.16),(.17,56,72,102,.16),(.17,60,64,84,.16),(.34,56,76,112,.8),(.34,56,72,100,.8),(.34,60,67,92,.8),(.34,47,48,105,.8),(.34,47,36,90,.8)],1.5)
ui('win',lay((fan,0,1),(fade(cut(src('opengameart/applause-1'),2,1.35),.3,.5),.15,.3)),1.5,.75,.5)
ui('intro',calgi([(0,47,43,70,.1),(.1,47,43,78,.1),(.2,47,43,88,.1),(.3,47,48,112,.6),(.3,48,60,80,.5),(.3,48,67,80,.5)],.95),.95,.7,.35)
# Tribün
bed=lp(even(src('opengameart/crowd-1'),1),5200)
save(O+'crowd_loop.wav',rms(loop(bed,8,1.5),.12),32000)
cheer=src('e:crowd-cheer');boo=src('e:crowd-boo');app=src('opengameart/applause-1')
def swell(x,a,d):
    x=pad(x,d).copy();n=int(a*SR);x[:n]*=np.linspace(0,1,n)**.7;return x
mac('crowd_goal',lay((cheer,0,1),(rs(cheer,.88),.05,.7),(cut(app,3,4.1),.2,.3)),4.2,.85,1.4)
mac('crowd_ooh',swell(lay((lp(rs(cut(boo,.3,1.9),1.06),2600),0,1),(cut(bed,2,1.8),0,.35)),.18,1.8),1.8,.75,.9)
mac('crowd_groan',swell(lay((lp(rs(cut(boo,1,2.2),.86),2200),0,1),(cut(bed,4,2.2),0,.35)),.12,2.2),2.2,.75,1.1)
mac('applause',cut(app,1.5,2.4),2.4,.6,.9)
w=src('e:whistle-referee');mac('whistle',w,.55,.6)
k=fade(cut(w,0,.32),.004,.05);u=np.concatenate([cut(w,0,.3),np.tile(loop(cut(w,.14,.24),.14,.08),3)])
mac('whistle_end',lay((k,0,1),(k,.4,1),(fade(u,.004,.12),.8,1)),1.6,.6,.15)
# Top ve saha
mac('kick',vur(src('e:ball-kick')),.22);mac('dribble',lp(src('e:ball-bounce'),3500),.24,.7)
mac('swish',lay((hp(src('e:cloth-flag'),700),0,.6),(hp(src('e:swipe-cloth'),900),.02,1)),.45,.5,.2)
mac('rim',lay((src('impact-sounds/impactMetal_medium_002'),0,1),(src('e:ball-bounce'),0,.7)),.6,.7,.25)
mac('buzzer',even(rs(src('e:car_horn-honk'),.8),.1),1.0,.5,.08)
mac('racket',vur(src('e:racket-hit')),.2,.75);mac('bounce_tennis',rs(src('e:ball-bounce'),1.7),.12,.6)
# Pist
mac('rev',src('e:motorcycle-pass')[int(1.6*SR):],1.1,.7,.4)
mac('beep',src('e:note-wood_block'),.2,.6)
mac('beep_go',lay((src('e:whistle-referee'),0,1)),.5,.55,.12)
mac('crash',vur(src('e:impact-car')),.5,.85,.2);mac('skid',cut(src('e:tyres-screech'),.25,.6),.6,.5,.25)
tr=even(src('e:tractor-idle'),.4)
for n,k in (('low',1.5),('mid',2.5),('high',3.7)):
    y=rs(tr,k);y=loop(y,2,.35);save(O+f'engine_{n}.wav',rms(np.tile(lp(y,4200),2),.16),32000)
# Ring
mac('punch',vur(src('e:hit-punch')),.24,.75);mac('punch_heavy',lay((vur(src('e:punch-body')),0,1),(src('impact-sounds/impactPunch_heavy_001'),0,.8)),.4,.9,.15)
mac('block',src('impact-sounds/impactSoft_medium_001'),.18,.7)
mac('bell',src('impact-sounds/impactBell_heavy_002'),1.4,.75,.6)
# Atletizm ve havuz
mac('gun',vur(src('e:cap_gun-shot')),.5,.85,.2);mac('step',vur(src('impact-sounds/footstep_concrete_001')),.12,.55,.03)
mac('hurdle',src('impact-sounds/impactPlank_medium_002'),.32,.7,.12)
mac('splash',vur(src('e:splash-plunge')),.75,.75,.25);mac('stroke',vur(src('e:splash-small')),.32,.55,.12)
print(sorted(used))
