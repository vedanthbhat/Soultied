# Trap Swap's six machines and Trust Fall's ten rooms. python3 others.py
import json,os
from tied import F
HERE=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(HERE,'../../native/SoultiedCore/Sources/SoultiedCore/Games/')
P=json.load(open(os.path.join(HERE,'paths.json'))) if os.path.exists(os.path.join(HERE,'paths.json')) else {}
q=lambda s:'"'+s+'"'
L=lambda a,p='                ':'['+','.join('\n'+p+x for x in a)+('\n            ' if a else '')+']'
rows=lambda f:'            rows: [\n'+''.join('                '+q(''.join(r))+',\n' for r in f.g)+'            ]'
def both(f,u,c,t): f.put(u,c,t); return f.put(u,12-c-len(t),t[::-1])
# ================================================================ Trap Swap
tr=[]
def T(n,l,H,close=(4,9,0.75)): f=F(n,l,'','',H); f.close=close; f.put(2,4,'A').put(2,7,'B'); tr.append(f); return f
f=T('The conveyor','The floors are moving, and never the way you want.',44)
f.ledge(4,2,8).zone('belt',5,2,8,1,26); both(f,7,0,'===').coins(8,0,'c').coins(8,11,'c')
f.ledge(10,3,6).zone('belt',11,3,6,1,-30); f.ledge(13,0,5).zone('belt',14,0,5,1,30); f.ledge(13,7,5).zone('belt',14,7,5,1,-30)
f.ledge(16,4,4).put(19,5,'??'); f.ledge(19,0,3).ledge(19,9,3); f.ledge(22,2,8).zone('belt',23,2,8,1,-34).put(23,3,'g').put(23,8,'g')
f.ledge(25,0,4).ledge(25,8,4).zone('belt',26,0,4,1,34).zone('belt',26,8,4,1,-34).coins(27,1,'c').coins(27,10,'c')
f.ledge(28,4,4); f.ledge(31,0,4).ledge(31,8,4); f.ledge(34,3,6).zone('belt',35,3,6,1,38); f.ledge(37,1,3).ledge(37,8,3)
f.put(40,3,'######').door(41,5)
f=T('The popper','Hot popcorn, straight up. Step on a popper just before it blows.',46)
both(f,4,1,'===')
for c,ph in ((1,0),(9,1.6)): f.zone('steam',5,c,2,10,0,96,1.5,3.2,ph)
f.ledge(7,5,2); f.ledge(13,0,4).ledge(13,8,4); f.ledge(10,4,4)
f.coins(9,1,'c').coins(9,10,'c').put(16,5,'??')
f.zone('steam',14,5,2,12,0,96,1.7,3.0,0.8); f.ledge(16,0,2).ledge(16,10,2); f.ledge(19,3,2).ledge(19,7,2); f.ledge(22,0,3).ledge(22,9,3)
f.ledge(24,3,6).put(25,4,'g').put(25,7,'g')
for c,ph in ((0,1.6),(10,0)): f.zone('steam',27,c,2,11,0,96,1.5,3.2,ph)
f.ledge(27,0,3).ledge(27,9,3); f.ledge(30,4,4); f.ledge(33,1,3).ledge(33,8,3); f.ledge(36,0,4).ledge(36,8,4).coins(35,1,'c').coins(35,10,'c')
both(f,39,0,'=='); f.put(42,3,'######').door(43,5)
f=T('The mixer','Two great whisks. Ride a blade up, and mind who’s on the next one.',46)
both(f,4,0,'===')
for i in range(4): f.mv('wheel',11,5,2,4,0,8,i/4)
f.ledge(15,0,2).ledge(15,10,2).coins(16,0,'c').coins(16,11,'c'); f.ledge(18,3,6).put(19,5,'g')
for i in range(4): f.mv('wheel',25,5,2,-4,0,7,i/4)
f.coins(25,5,'cc'); f.ledge(29,0,2).ledge(29,10,2); f.ledge(32,2,3).ledge(32,7,3).put(35,2,'?').put(35,9,'?'); f.ledge(35,4,4)
f.ledge(38,1,3).ledge(38,8,3); f.put(41,3,'######').door(42,5)
f=T('The sweet trolley','Trolleys, both ways, all day. Hop on, hop off, or get shunted into the wall.',46)
both(f,4,1,'==='); f.mv('train',7,0,4,1,0,4.0); f.mv('train',10,0,4,-1,0,4.0,0.3).coins(12,3,'c').coins(12,8,'c')
both(f,13,0,'==='); f.ledge(16,4,4); f.mv('train',19,0,4,1,0,3.4,0.2); both(f,22,0,'====').put(25,1,'?').put(25,10,'?')
f.ledge(25,4,4).put(26,5,'g'); f.mv('train',28,0,5,-1,0,3.6); f.mv('train',31,0,5,1,0,3.6,0.5).coins(33,5,'cc'); both(f,34,1,'===')
both(f,37,0,'=='); f.put(40,3,'######').door(41,5)
f=T('Gumball drop','The machine’s sprung a leak. Look up.',44)
both(f,4,1,'===='); f.ledge(7,4,4); both(f,10,0,'====').coins(11,1,'c').coins(11,10,'c'); f.ledge(13,3,6); both(f,16,0,'===').put(16,5,'??'); f.ledge(19,3,6)
both(f,22,1,'~~~~'); f.ledge(25,4,4); both(f,28,0,'====').put(29,2,'g').put(29,9,'g'); f.ledge(31,3,6); both(f,34,1,'==='); both(f,37,0,'==')
f.put(40,3,'######').door(41,5)
for i,(c,ph) in enumerate(((1,0),(9.6,0.9),(5.4,1.8),(3,2.7),(7.6,3.6))): f.haz('pot',(c,39),(c,2.25),10,10,2.06,0.8,4.6,ph)
f=T('The fizz tank','It’s all bubbles in here. You’ll float further than you think.',58,(5,11,0.9))
f.grav=0.42; both(f,7,1,'==='); f.ledge(12,4,4).coins(15,5,'cc'); both(f,18,0,'===').put(21,0,'?').put(21,11,'?'); f.ledge(24,3,6).put(25,5,'g')
both(f,30,1,'==='); f.mv('slide',36,2,2,6,0,4); f.zone('bubbles',31,5,2,9,0,70,2.0,3.6); both(f,42,0,'===').coins(44,3,'c').coins(44,8,'c'); f.ledge(47,4,4)
f.put(52,3,'######').door(53,5)
o='import Foundation\n\n/* Trap Swap’s six machines (2.3), each racing course built round one: drawn, and climbed for the demo partner, by a\n * script. The courses before are in TrapCourses.swift, for racing a phone that hasn’t updated. */\n\nextension TrapSwap {\n    typealias Zone = Platform.Zone\n    typealias Hazard = Platform.Hazard\n    typealias MoverDef = Platform.MoverDef\n\n    public static let machineDefs: [CourseDef] = [\n'
for f in tr:
    p=P.get(f.name,[]); pl='['+', '.join(('%g'%x) for x in p)+']'
    o+=f'        CourseDef(\n            name: {q(f.name)},\n            line: {q(f.line)},\n            closing: Closing(wait: {f.close[0]}, speed: {f.close[1]}, accel: {f.close[2]}),\n            movers: {L(f.m)},\n{rows(f)},\n            traps: [],\n            path: {pl},\n            zones: {L(f.z)},\n            hazards: {L(f.hz)},\n            gravity: {f.grav}\n        ),\n'
open(OUT+'TrapMachines.swift','w').write(o+'    ]\n}\n')
# ================================================================ Trust Fall
tu=[]
def R(n,l,H): f=F(n,l,'','',H); f.put(2,4,'A').put(2,7,'B'); tu.append(f); return f
# 1: three stones, one's real
f=R('Which one?','Three stones on every step, and only one’s really there. Seer: left, middle or right?',34)
f.put(1,0,'############')
def three(f,u,real):
    for i,(c,w) in enumerate(((0,3),(4,4),(9,3))): f.ledge(u,c,w,'=' if i==real else 'f')
three(f,4,2); f.ledge(7,0,12); three(f,10,0); f.ledge(13,0,12); three(f,16,1); f.ledge(19,0,12).put(20,5,'cc'); three(f,22,0); f.ledge(25,0,12)
f.put(28,3,'#######').door(29,5); f.ledge(26,0,0)
# 2: thin air
f=R('Thin air','There are steps here. Honest. Only one of you can see them, so say “jump” and mean it.',38)
f.put(2,0,'^^^').put(2,9,'^^^')
for u,c in ((4,5),(7,8),(10,5),(13,1)): f.ledge(u,c,2,'i')
f.ledge(16,0,3); f.ledge(16,9,3).coins(17,10,'c')
for u,c in ((19,4),(22,8),(25,5),(28,1)): f.ledge(u,c,2,'i')
f.ledge(31,3,3); f.put(34,5,'#######').door(35,8)
# 3: a long way down
f=R('The long way down','Down, this time. One slab in every floor is only painted on. Drop through the right one.',52)
f.g=[['.']*12 for _ in range(52)]; f.grav=0.5
f.put(0,0,'#'*12).put(1,0,'#'*12)
f.put(49,4,'A').put(49,7,'B')
def slab(u,fake,w,ex=''):
    f.ledge(u,0,12); f.ledge(u,fake,w,'f')
slab(47,1,3); slab(40,8,3); f.put(41,3,'^^'); slab(33,4,3); f.put(34,1,'^').put(34,8,'^^'); slab(26,9,3); f.put(27,5,'g')
slab(19,0,3); f.put(20,6,'^^^'); slab(12,6,3); f.put(13,1,'g').put(13,10,'^'); f.put(2,0,'^^^').put(2,9,'^^^').door(2,5)
# 4: darts
f=R('The dart hall','Darts in the walls. Only the seer hears the click. Shout “duck” (well, “jump”).',40)
for i,(u,c,w) in enumerate(((4,3,9),(9,0,9),(14,3,9),(19,0,9),(24,3,9),(29,0,9))): f.ledge(u,c,w)
for u,c in ((6.5,0),(11.5,10),(16.5,0),(21.5,10),(26.5,0)): f.ledge(int(u+0.5),c,2)
for i,u in enumerate((5,10,15,20,25,30)): f.haz('dart',((-3,u) if i%2 else (12.5,u)),((12.5,u) if i%2 else (-3,u)),16,5,0.9,1.0,3.4-0.15*i,i*0.7)
f.ledge(32,10,2); f.put(35,0,'########').door(36,2)
# 5: spikes that wait
f=R('Mind your step','The floor bites. The seer knows where. Walk when you’re told, jump when you’re told.',36)
f.ledge(4,0,10).put(5,3,'p').put(5,7,'p'); f.ledge(7,10,2); f.ledge(10,0,10).put(11,8,'p').put(11,5,'p').put(11,2,'p'); f.ledge(13,0,2)
f.ledge(16,2,10).put(17,4,'p').put(17,8,'p').put(17,9,'p'); f.ledge(19,10,2); f.ledge(22,0,10,'=').put(23,7,'p').put(23,3,'p'); f.ledge(25,0,2,'v'); f.ledge(28,2,8).put(29,6,'p')
f.put(31,5,'#######').door(32,9)
# 6: doors
f=R('Two doors','One goes home. One goes back to the start. They look exactly the same.',36)
f.ledge(4,3,6); both(f,7,0,'==='); f.put(10,3,'h').put(10,8,'h'); f.ledge(10,5,2); f.ledge(13,0,4,'f').ledge(13,8,4); f.ledge(16,4,3); f.put(19,6,'h')
f.ledge(19,1,3).ledge(19,8,3,'f'); f.ledge(22,3,6,'v'); both(f,25,0,'==='); f.put(28,2,'h'); f.ledge(28,4,4); f.put(31,0,'####').put(31,8,'####'); f.put(32,1,'FF').put(33,1,'FF').door(32,9)
# 7: wind only the seer can see
f=R('The held breath','The temple breathes. Only the seer can see which way. Go when they say go.',42)
f.ledge(4,0,4); f.ledge(7,5,2); f.ledge(10,9,3).put(10,2,'^') if False else f.ledge(10,9,3)
f.ledge(10,0,3); f.zone('wind',10,0,12,7,-40,0,1.5,3.2); f.ledge(13,5,2); f.ledge(16,0,2).ledge(16,9,3); f.put(17,9,'^')
f.ledge(19,4,3); f.zone('wind',19,0,12,7,40,0,1.5,3.0,0.6); f.ledge(22,8,2).ledge(22,0,2); f.ledge(25,3,2,'v'); f.ledge(25,10,2); f.ledge(28,6,3,'i')
f.zone('wind',28,0,12,8,-44,0,1.3,2.8); f.ledge(31,1,3).put(32,1,'^'); f.ledge(34,5,2); f.put(37,6,'######').door(38,9)
# 8: the moon pool
f=R('The moon pool','You weigh nothing here, and half the stones are only reflections.',56)
f.grav=0.42; f.put(2,0,'^^^').put(2,9,'^^^')
f.ledge(8,0,3).ledge(8,9,3,'f'); f.ledge(15,4,3,'f').ledge(15,8,3); f.ledge(22,1,3).ledge(22,6,3,'f'); f.ledge(29,8,3,'i').ledge(29,2,3,'f'); f.put(30,3,'c')
f.ledge(36,4,3); f.haz('dart',(12.5,38),(-3,38),16,5,1.4,1.0,3.6); f.ledge(43,0,2,'f').ledge(43,9,3); f.put(50,1,'########').door(51,3)
# 9: blindfold
f=R('Blindfold','One of you can’t see a thing. The other can see everything. Good luck.',34)
f.dark=True; f.put(2,0,'^^').put(2,10,'^^'); f.ledge(4,7,3); f.ledge(7,3,3).put(8,3,'^'); f.ledge(10,0,2).ledge(10,7,4,'f'); f.ledge(13,3,3); f.ledge(16,7,3).put(17,9,'^')
f.ledge(19,10,2).ledge(19,3,3,'v'); f.ledge(22,6,3); f.ledge(25,2,3).ledge(25,9,3,'f'); f.ledge(28,0,2); f.put(30,3,'########').door(31,8)
# 10: the idol
f=R('The idol','You’ve woken it up. Lava below, darts in the walls, and it lies about everything. Climb.',64)
f.tide=(5,9.5); three(f,4,0); f.ledge(7,0,12); f.put(8,6,'p'); f.ledge(10,9,3).ledge(10,1,3,'f'); f.ledge(13,5,2,'i'); f.ledge(16,0,4); f.haz('dart',(-3,17),(12.5,17),16,5,0.9,1.0,3.2)
f.ledge(19,5,3,'v'); f.ledge(22,9,3); f.zone('wind',22,0,12,6,-36,0,1.4,3.0); f.ledge(25,4,3); f.put(28,1,'h').put(28,8,'h'); f.ledge(28,3,4); three(f,31,2); f.ledge(34,0,12); f.put(35,3,'p').put(35,8,'p')
f.ledge(37,0,2).ledge(37,10,2,'f'); f.ledge(40,3,2,'i'); f.ledge(43,7,3); f.haz('dart',(12.5,44),(-3,44),16,5,0.9,1.0,3.0,1); f.ledge(46,3,2,'v'); f.ledge(49,0,3).ledge(49,5,3,'f'); f.ledge(52,4,3); f.ledge(55,8,3,'v'); f.put(57,0,'####').put(57,7,'...')
f.put(58,0,'FF').put(59,0,'FF'); f.ledge(57,4,4); f.put(60,8,'####').door(61,9)
o='import Foundation\n\n/* Trust Fall’s ten rooms (2.3): each has one thing only the seer can tell you. Drawn, and climbed to be sure there’s a\n * way, by a script. The levels before are in TrustLevels.swift, for climbing with a phone that hasn’t updated. */\n\nextension TrustFall {\n    typealias Zone = Platform.Zone\n    typealias Hazard = Platform.Hazard\n    typealias MoverDef = Platform.MoverDef\n\n    public static let roomDefs: [LevelDef] = [\n'
for f in tu: o+=f'        LevelDef(\n            name: {q(f.name)},\n            line: {q(f.line)},\n            movers: {L(f.m)},\n{rows(f)},\n            zones: {L(f.z)},\n            hazards: {L(f.hz)},\n            gravity: {f.grav}, dark: {"true" if f.dark else "false"}, wait: {f.tide[0]}, rise: {f.tide[1]}\n        ),\n'
open(OUT+'TrustRooms.swift','w').write(o+'    ]\n}\n')
