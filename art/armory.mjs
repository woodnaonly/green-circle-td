// Emerald Loop :: reliquary forge
// node art/armory.mjs + Inkscape 1.4 rebuilds this editable vector art.
// No SVG renderer, shader or build tool is required on the device.
// 192² masters: pad at (96,132), articulated crown pivot (96,79).
import {execFileSync} from 'node:child_process'
import {writeFileSync,mkdtempSync,rmSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {tmpdir} from 'node:os'
import {join} from 'node:path'

const output=fileURLToPath(new URL('../assets/',import.meta.url))
const dir=mkdtempSync(join(tmpdir(),'emerald-armory-'))
const ink='#1b192b', pearl='#fff9cc', gold='url(#gold)', brass='url(#brass)', iron='url(#iron)', ebony='url(#ebony)'
const defs=[]
function grad(id,colors,axis='x'){
  const attrs=axis==='y'?'x2="0" y2="1"':axis==='r'?'cx=".32" cy=".24" r=".78"':''
  const type=axis==='r'?'radialGradient':'linearGradient'
  const stops=colors.split(' ').map((c,i,a)=>`<stop offset="${i/(a.length-1)}" stop-color="#${c}"/>`).join('')
  defs.push(`<${type} id="${id}" ${attrs}>${stops}</${type}>`)
  return `url(#${id})`
}
grad('gold','b34c1e f8aa33 fff2a4 f6c250 dc7624 8b361e')
grad('brass','fff4a0 f9af38 c5661e 793222','y')
grad('iron','505679 b5dcef f8fff2 9299b5 515275 302b4b')
grad('ebony','3d3652 736681 494361 272439 18152c')
const opal=grad('opal','ffffff 8dfdee 21e4bb 016758','r')
const ruby=grad('ruby','fffed7 ff975e ea304a 891330','r')
const ice=grad('ice','ffffff c4ffff 40ddff 1089d4 31488b','r')
const lime=grad('lime','ffffc6 dbff43 78dc0f 168531','r')
const amethyst=grad('amethyst','ffffff f7bfff c467fb 6b2ad7 3a1887','r')
const sun=grad('sun','ffffff ffffbe ffc832 e9600a','r')
const palettes=[
 ['#91ffc6','#1baf7c','#085559',opal],
 ['#ceffff','#358ddc','#26447e',ice],
 ['#deff64','#73b619','#345018',lime],
 ['#ffce82','#f14d27','#982236',ruby],
 ['#f1bbff','#9847ea','#491d86',amethyst],
 ['#ffef76','#ec8c14','#9c3633',sun],
]
const style=(fill,w,stroke)=>`fill="${fill}" stroke="${w?stroke:'none'}" stroke-width="${w}"`
const path=(fill,d,w=0,stroke=ink)=>`<path d="${d}" ${style(fill,w,stroke)}/>`
const oval=(fill,x,y,rx,ry=rx,w=0,stroke=ink)=>`<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" ${style(fill,w,stroke)}/>`
const line=(d,w=3,c=ink)=>path('none',d,w,c)
const group=(attrs,s)=>`<g ${attrs}>${s}</g>`
const tr=(v,s)=>group(`transform="${v}"`,s)
const mirror=s=>s+tr('scale(-1 1)',s)
const at=(x,y,s)=>tr(`translate(${x} ${y})`,s)
const s=(x,y,z,art)=>tr(`translate(${x} ${y}) scale(${z})`,art)
const pale=(a,s)=>group(`opacity="${a}"`,s)
const glint=(x,y,r,c=pearl)=>s(x,y,r/12,path(c,'M0-14 3-3 12 0 3 3 0 14 -3 3 -12 0 -3-3Z'))
const jewel=(x,y,r,gem)=>at(x,y,oval(gold,0,0,r+4,r+4,4)+oval(gem,0,0,r,r,2.5)+oval('#fff',-r*.31,-r*.39,r*.24))
const plates=(y,w,h,tone)=>at(0,y,path(tone,`M-${w} 0 Q0 31 ${w} 0 V${h} Q0 ${31+h} -${w} ${h}Z`,4.5))
const designs=[]

function body(p,decoration,mythic=false){
  const [high,mid,dark,gem]=p
  const pontoon=path(ebony,'M-59 5 -49-7 49-7 59 5 59 20 39 33 0 39 -39 33 -59 20Z',7)+
    path(iron,'M-57 4 -39-10 39-10 57 4 41 17 0 23 -41 17Z',4)+
    line('M-43 17v10 M43 17v10',4)+line('M-31 26 0 31 31 26',3,gold)
  const keep=path(ebony,'M-46 8 -43-44 43-44 46 8 33 19 0 23 -33 19Z',5)+
    path(dark,'M-42-37 42-37 34 11 0 20 -34 11Z')+
    path(mid,'M-29-38 27-38 21 10 0 16 -21 10Z')+
    mirror(path(brass,'M-46-36 -27-32 -27 8 -32 17 -50 9 -44 1Z',4)+
           line('M-41-24 -42 3',5,high)+line('M-36-20 -36-4',3))
  const collar=oval(ebony,0,-36,51,18,6)+plates(-38,51,12,gold)+
    oval(iron,0,-39,50,15,4)+oval(ink,0,-40,37,10,3)+line('M-34-38 Q0-24 34-38',4,high)
  const crest=path(gold,'M-21-18 0-26 21-18 17 8 0 21 -17 8Z',4)+
    path(dark,'M-15-14 0-20 15-14 11 4 0 14 -11 4Z',3)+
    path(gem,'M0-17 9-4 0 9 -9-4Z')+path(pearl,'M0-17 0-4 -9-4Z')
  const wing=mirror(path(gold,'M-36-25 -73-43 -64-15 -71-19 -58 7 -32-1Z',5)+
    path(high,'M-40-20 -65-34 -54-14Z')+line('M-60-10 -44-4',3))
  return (mythic?wing:'')+pontoon+keep+collar+crest+decoration
}
function add(name,p,foot,head){
  designs.push({name,bottom:body(p,foot,designs.length>=6),head:at(0,-53,head)})
}

// Hooded hawk; strung yew bow and emerald feather vanes.
const vane=mirror(path('#0f6450','M-33-10 Q-65-18 -77-52 L-61-48 -66-63 Q-30-65 -24-43Z',5)+
  path('#63ef97','M-32-40 -61-56 -42-39 -65-45 -52-32 -30-23Z'))
const ranger=mirror(path('#147257','M-13 11 -46 1 -40-39 -59-49 Q-25-62 -8-35Z',5)+
  path('#4ce795','M-27-28 -48-44 -23-38Z'))+
  path('#178858','M-36-15 Q-32-40 1-65 Q40-36 36-11 L21 14 -25 13Z',6)+
  path('#5cec89','M-32-13 Q-27-40 1-61 Q17-48 25-35 L5-41 -18-18Z')+
  path(ink,'M-28-11 Q-18-25 0-31 Q24-23 27-6 L17 15 -16 15Z',6)+
  mirror(path('#bcfff1','M-22-11 -6-4 Q-15 9 -22-11Z'))+
  path(gold,'M0-14 9-3 0 9 -9-3Z',3)+path(gold,'M0-52 10-39 0-26 -10-39Z',3)+oval(opal,0,-39,5)+
  line('M-46-19 3 12 60-27',3,pearl)+
  path(gold,'M-56-35 Q-50-2 -13 5 L1 14 Q42 11 56-36 L63-37 Q56 10 1 27 Q-52 17 -64-38Z',5)+
  path('#f2a44f','M18 12 66-29 72-16 75-44 47-37 58-31 12 6Z',4)+
  path(pearl,'M57-36 71-41 65-30Z')+mirror(oval('#92532e',-29,11,9,8,4))+jewel(0,18,7,opal)
add('archer',palettes[0],vane,ranger)

function shard(gem,high) {
  return path(gem,'M0-64 24-22 13 8 0 22 -15 9 -26-22Z',5)+
    path(high,'M0-57 -7-15 -22-22Z')+path('#fff','M0-57 5-16 -7-15Z')+
    pale(.36,path(ink,'M5-16 21-22 11 6 0 17Z'))+line('M-20-21 -5-15 20-21',3,'#fff')
}
const frost=mirror(tr('translate(-36 -4) rotate(-31) scale(.65)',shard(ice,'#d4feff')))+
  path('#183069','M-47-14 -16-38 0-22 21-40 46-14 36 9 0 28 -36 10Z',5)+shard(ice,'#cdfcff')+
  mirror(path(iron,'M-49-22 Q-33 3 -8 5 L-4 21 -30 14Z',5))+
  glint(-13,-27,15,'#fff')+glint(34,-50,8,'#fff')+jewel(0,15,7,ice)
const frostFins=mirror(path('#247abc','M-43-38 -67-49 -58-14 -64-15 -49 10 -38 7Z',4)+path('#abffff','M-62-42 -46-34 -45-9Z'))
add('frost',palettes[1],frostFins,frost)

const thorn=mirror(path('#7f439d','M-35 9 -60-3 -70-28 -58-26 -60-46 -34-39Z',5)+
  path('#c878d8','M-65-20 -50-18 -44 0Z')+oval(lime,-53,-26,6,6,2))
const poison=mirror(path('#9663cb','M-23-25 Q-45-23 -56-47 L-59-18 Q-53-5 -42 0Z',4))+
  path(ebony,'M-44-13 Q-52 25 0 31 Q53 26 44-13Z',6)+
  oval(gold,0,-12,50,18,5)+oval(lime,0,-14,42,11,4)+
  path(lime,'M-36-18 Q-24-35 -29-45 Q-10-36 -2-63 Q24-58 16-40 Q37-49 36-19 Q39-8 14-6 L12 10 Q5 16 4-3 Q-19-8 -36-18Z',4)+
  path('#edff6a','M-19-28 -7-46 0-36 9-53 6-28 17-26 14-14 -19-19Z')+
  mirror(path(ink,'M-20-29 -4-24 Q-10-8 -20-29Z'))+
  oval(lime,-38,-49,7,7,3)+oval(lime,33,-57,5,5,3)+oval(lime,46,-33,6,6,3)+
  path(lime,'M-33-9 -17-3 -22 10 Q-28 17 -31 9Z',3)
add('poison',palettes[2],thorn,poison)

// Bombard: a flared muzzle, brass pivots and riveted skid.
function mortar(glow,shell,flares=true){
  return tr('rotate(34)',path(ebony,'M-27 16 -33-31 32-31 26 16 Q1 45 -27 16Z',6)+
    path(shell,'M-23-24 -12 21 -3 28 11 22 23-26Z',4)+
    plates(-33,34,12,gold)+oval(brass,0,-33,35,20,5)+
    oval(ink,0,-34,26,14,4)+oval(glow,-2,-31,18,9)+oval('#fffadd',-6,-29,9,4)+
    line('M-23-45 Q-5-54 19-47',4,pearl)+(flares?glint(21,-49,14):''))
}
const wheels=mirror(oval(ebony,-44,-21,16,24,5)+jewel(-45,-22,8,ruby))
const carriage=path(iron,'M-44 15 -36-4 -3-21 31-8 41 16 21 27 -23 27Z',5)+
   mirror(oval(ebony,-29,11,12,13,4)+oval(gold,-30,11,5))
add('cannon',palettes[3],wheels,carriage+mortar(sun,iron)+jewel(-21,9,10,ruby))

const coils=mirror(path(gold,'M-39 2 -67-22 -54-22 -68-44 -29-38Z',5)+
   line('M-51-29 -38-11',4,'#dfadff')+oval(amethyst,-51,-24,6,6,3))
const forks=mirror(path(gold,'M-16 24 -54 0 -62-48 -44-32 -33-2 -3 2Z',5)+
   path('#ffedb1','M-56-37 -52-15 -41-6Z')+
   path(ink,'M-45-30 -30-47 -23-30 -13-12 -36 5Z',4))
const stormEye=oval(amethyst,0,-18,37,37,6)+line('M-24-38 Q-3-61 24-38',5,pearl)+
   path('#fffeb8','M-2-49 -24-9 -6-9 -11 17 23-23 6-23 15-49Z',4,'#412371')+glint(-24,-42,11,'#fff')
add('lightning',palettes[4],coils,forks+stormEye)

const mallet=mirror(line('M-12 8 -51-42',10,ink)+line('M-12 8 -51-42',5,pearl)+jewel(-51,-44,9,ruby))
const skin=path('#ce2540','M-42-18 42-18 38 17 Q0 33 -38 17Z',6)+
   path(brass,'M-42-18 -31-11 -26 10 -18-10 0 12 17-10 25 9 32-12 42-17 38 12 0 27 -38 12Z',3)+
   oval(gold,0,-13,46,25,5)+oval('#fff3ac',0,-14,37,17,3,'#a44c25')+
   path('#be342d','M0-27 7-19 23-20 14-13 22-4 7-8 0 0 -6-8 -23-5 -15-14 -22-20 -8-19Z')+
   oval(sun,0,-14,9,6,2)+jewel(0,17,8,ruby)
const tassels=mirror(path('#ce263a','M-37-42 -65-33 -54-20 -69-6 -43 11Z',5)+line('M-49-35 -49-18 -59-9',4,'#ffc85f'))
add('aura',palettes[5],tassels,mallet+skin)

// Ascended forms get an extra gilded mantle and a larger crown.
const dragonWings=mirror(path('#268fca','M-13 3 -58-48 -85-40 -81-11 -63-21 -54-4 -36-5 -26 17Z',5)+
  path('#a1fffd','M-21-11 -57-44 -38-9 -56-20 -57-36 -76-21 -78-36 -59-43Z'))
const wyrm=mirror(path(iron,'M-24-17 Q-48-37 -43-68 L-11-38Z',5))+
   path(ice,'M-39-32 -13-27 0-57 14-25 36-33 29-5 16 18 -18 18 -28 1Z',5)+
   mirror(path(ink,'M-29-22 -4-10 Q-24 4 -29-22Z')+oval('#efffff',-15,-12,4))+
   path('#c8ffff','M-21 1 0-8 19 2 17 20 0 26 -18 19Z',4)+
   mirror(path('#21415d','M-15 3 -5 9 -12 10Z')+path(pearl,'M-16 15 -9 16 -11 26Z',2))+glint(12,-36,10,'#fff')
add('frost_dragon',palettes[1],frostFins,dragonWings+wyrm)
const vials=mirror(path(lime,'M-45-51 -54-49 -58-41 -58-3 -45 8 -34-1 -34-42Z',5)+
  oval(iron,-46,-43,12,5,3)+oval(iron,-46,-3,12,5,3)+line('M-51-36v20',4,pearl))
const mask=path('#fff1ce','M-20 5 Q-19-19 0-18 Q20-15 20 4 L11 12 10 20 -10 20 -11 13Z',4)+
  mirror(path(ink,'M-15-4 -2 1 Q-11 13 -15-4Z')+line('M-4 14v6',2))
add('plague_doom',palettes[2],vials,carriage+tr('scale(-1 1)',mortar(lime,'#6a9728'))+
  at(20,6,mask)+oval(lime,-17,-58,6,6,3)+oval(lime,-56,-56,5,5,3))

const moon=path(gold,'M-49-49 C-57 51 56 55 49-49 C33-1 -31 2 -49-49Z',5)+
   path(pearl,'M-45-30 Q0 37 45-30 Q2 55 -45-30Z')+
   oval(ice,0,-37,18,18,4)+glint(0,-37,14,'#fff')+jewel(0,19,7,ice)
const ribbons=mirror(path('#7068e8','M-36-14 -58-30 -78-26 -62-13 -76 1 -56-3 -36 4Z',4)+line('M-38-8 -63-18',3,pearl))
add('lunar_temple',palettes[1],ribbons,moon)
const arc=mirror(path(gold,'M0-38 -30-55 -67-38 -77-7 -46-22 -29-7 -8-12Z',5)+
   path('#e2bdff','M-13-26 -29-43 -56-31 -32-35Z')+
   path(ice,'M-29-54 -67-46 -43-64Z',3)+line('M-67-17 0 16',3,'#fff'))
const arrow=path(iron,'M-8 27 -7-32 -20-26 0-70 20-26 7-32 8 27Z',5)+
   path('#9f5dff','M0-59 1 8 8-31Z')+jewel(0,6,11,amethyst)
add('storm_shrine',palettes[4],coils,arc+arrow)
const glaciers=mirror(tr('translate(-43 -1) rotate(-31) scale(.75)',shard(ice,pearl)))
add('cryo_fortress',palettes[1],vials.replaceAll(lime,ice),glaciers+carriage+mortar(ice,'#419bec',false)+s(-18,10,.52,shard(ice,'#fff')))
const horns=mirror(path(gold,'M-15 15 Q-76 10 -64-48 L-44-18 -9-29Z',5)+path(amethyst,'M-55-24 -45-8 -24-14 -30 4 -50-7Z'))
const watcher=path(amethyst,'M0-68 42-23 0 23 -42-23Z',6)+
   path('#d09dff','M0-60 0-19 -35-23Z')+
   path(lime,'M-31-22 Q0-54 31-22 Q1 9 -31-22Z',5)+
   path(ink,'M0-38 Q17-24 0-6 Q-17-23 0-38Z')+oval('#fff',4,-29,4)
add('wither_altar',palettes[4],thorn,horns+watcher+s(0,14,.8,mask))

// The twelve level-four crests replace the articulated head, not the pad.
// The same cells are painted on the build forecast and promotion cards.
// Centre the pivot at (0,0): top clearance 79 px, side clearance 96 px.
const deadeye = mirror(
  path('#0a6156','M-19 21 -52-15 -72-66 -34-49 -25-29Z',5)+
  path(gold,'M-65-57 -45-46 -31-22 -52-31Z',3)
) + s(-9,2,.91,ranger) +
  path(iron,'M-40 2 41-38 57-19 -34 17Z',5)+
  line('M-35 6 45-32',3,pearl)+
  jewel(44,-31,26,opal)+oval(ink,43,-31,14)+
  path(pearl,'M43-56 47-35 68-31 47-27 43-6 39-27 20-31 39-35Z')+oval(ruby,43,-31,5)
const galeBolt=path(gold,'M-6-2 -6-42 -18-32 0-69 18-32 6-42 6-2Z',5)+
  path('#fffee3','M0-61 11-40 0-45Z')
const gale=mirror(path('#30ad77','M0 11 -56-7 -83-32 -41-26Z',6)+
  path('#aaffcc','M-67-26 -34-15 -42-10Z'))+
  at(0,0,[-32,0,32].map(deg=>tr('translate('+deg*.47+' 0) rotate('+deg+')',galeBolt)).join(''))+
  path('#168475','M-53-11 -24-19 0-6 24-19 53-11 29 22 -29 22Z',5)+
  mirror(path(brass,'M-34-15 -77-26 -68-3 -35 12 -14 9Z',4)+line('M-63-15 -41 2',4,pearl))+
  jewel(0,6,17,opal)

const novaSpike=path(iron,'M0-52 -10-33 0-22 10-33Z',4)+path('#42f9ff','M0-46 -4-33 1-26 6-34Z')
const nova=mirror(path('#1366cb','M-18 19 -72-21 -70-42 -34-18 -22-29Z',5))+
  at(0,-16,oval('#1d4077',0,0,42,42,5)+oval(ice,0,0,38,38,3)+
  oval('#285c96',0,0,26,26,4,'#cbffff')+
  Array.from({length:8},(_,i)=>tr('rotate('+i*45+')',novaSpike)).join('')+
  glint(0,0,18,'#eaffff')+oval('#fff',0,0,7))
const lance=mirror(path(iron,'M-13 21 -51 0 -62-29 -32-22 -18 0Z',5)+
  path(ice,'M-54-21 -33-14 -32-5 -48-7Z'))+
  path(ice,'M0-72 -26-14 -13-17 -11 18 0 29 11 18 13-17 26-14Z',6)+
  path('#fff','M0-64 -19-20 -5-30 0 12Z')+
  mirror(path(gold,'M-9 14 -44-7 -32 15 -9 22Z',4))+jewel(0,10,10,ice)+glint(10,-45,10)

const venom=mirror(path('#5e2898','M-17 25 -55-11 -64-53 -32-36Z',6)+
   path(lime,'M-29 0 Q-60-14 -55-49 Q-48-21 -22-21Z',4))+
   oval(lime,0,-19,36,37,5)+path('#b2f21f','M-22-38 -17-61 -4-52 4-70 16-49 27-57 23-29Z',4)+
   s(0,-14,1.49,mask)+oval(lime,0,16,7,10,3)
const cloud=mirror(oval(lime,-43,-18,26,23,5)+oval('#ebff81',-51,-26,8))+
  oval(lime,6,-38,29,27,5)+oval(lime,-24,-35,19,19,4)+
  path(lime,'M-55-17 Q-42-29 -26-27 Q-14-46 9-33 Q33-43 42-13 L29 10 -39 14Z')+
  mirror(path(ink,'M-25-24 -6-19 Q-12-5 -25-24Z'))+
  path(ebony,'M-42-9 Q1 1 42-9 Q37 26 0 28 Q-37 25 -42-9Z',5)+plates(-11,42,9,gold)+
  jewel(0,15,9,lime)+oval(lime,-56,-55,9,9,4)+oval(lime,51,-48,7,7,3)+glint(11,-49,13)

const cluster=carriage+s(-5,-29,.68,mortar(sun,iron,false))+
   s(-35,1,.69,mortar(sun,iron,false))+s(28,-2,.75,mortar(sun,iron,false))+jewel(-7,14,9,ruby)
const tremor=path('#902a34','M-68 1 -59-49 -48-33 -24-52 -7-3Z',5)+
   path('#ff9c33','M-55-31 -37-17 -20-34 -30 2 -50 3Z')+carriage+
   tr('translate(4 -5) scale(1.4 1.16)',mortar(ruby,brass,false))+
   jewel(-33,9,14,sun)+glint(16,-58,9)

const link=oval(gold,0,0,22,16,5)+oval(amethyst,0,0,12,8,3)+glint(-8,-10,7)
const chain=at(0,-20,Array.from({length:6},(_,i)=>tr('rotate('+i*60+') translate(0 -34)',link)).join(''))+
   s(0,-1,.82,stormEye)
const smite=mirror(path(gold,'M-11 12 -55-7 -70-56 -50-42 -47-58 -28-13Z',6)+
   path(amethyst,'M-53-29 -35-13 -36-5Z'))+
   path('#712aa9','M0-65 -29-31 -27 5 0 23 29 5 29-31Z',5)+
   path(gold,'M-2-68 -33-9 -10-14 -20 27 34-37 8-31 30-68Z',5)+
   path(pearl,'M1-63 -23-18 -10-22 17-63Z')+glint(15,-45,10,'#fff')

const beat=mallet+path('#b52f52','M-49-44 -20-37 0-65 18-37 47-44 24 8 -25 8Z',5)+
   glint(0,-36,20,'#ffcf5e')+s(-32,2,.77,skin)+s(30,0,.84,skin)
const fortune=mirror(path('#9a1e38','M-15 9 -53-2 -67-39 -30-18Z',6)+
   path(gold,'M-57-28 -44-24 -23 6 -43-2Z',3))+
   oval(gold,0,-19,44,44,6)+oval(brass,0,-19,33,33,3,'#a34b24')+
   oval(gold,0,-19,28,28,3,'#ffe095')+path('#7c2a20','M-13-32 13-32 13-6 -13-6Z',4)+
   path('#ffd26a','M-7-26 7-26 7-12 -7-12Z')+glint(-25,-48,15,'#fff')+
   mirror(path(gold,'M-54-12 -16 8 -3 5 -3 26 -32 22Z',4))+jewel(0,17,9,ruby)
const paths=[[deadeye,gale],[nova,lance],[venom,cloud],[cluster,tremor],[chain,smite],[beat,fortune]]

function flare(c) {
  return path(c,'M-19-6 -40-30 -7-17 7-41 14-15 56 0 13 13 5 37 -8 17 -42 24 -24 6Z')+
      path('#fffde6','M-16-1 -25-15 -1-6 5-23 8-6 31 0 5 4 1 21 -5 8 -25 14Z')
}
const shots=[
  path(gold,'M-57-6 -12-6 -20-18 34 0 -20 18 -12 6 -58 6 -77 16 -73 0 -77-15Z',6)+
  path('#99ffd4','M-15-13 29 0 -9-1Z')+line('M-66 0 -15 0',4,'#fffdb7'),
  tr('rotate(90) scale(.86 1)',shard(ice,'#efffff'))+glint(12,-9,12,'#fff'),
  path(lime,'M-59-12 -21-14 Q22-46 30-2 Q22 37 -19 18 L-46 22 -35 4Z',6)+
  oval('#ffffc0',4,-10,10,6)+oval(lime,-65,14,6,6,3),
  path(sun,'M-74-20 -43-15 -55-27 7-15 11 12 -65 23 -44 8Z',4)+
  oval(ebony,0,0,29,29,6)+oval(sun,0,0,16,16,4)+oval(pearl,-9,-12,8,6),
  flare('#ffa82f'), flare('#74deff'),
]

// Environment: hand-layered terrain silhouettes, embossed crests, boss rings.
const glade=['#113d3b','#13604d','#348352','#77b952','#c3d970']
const hoar=['#0c334d','#255879','#508aad','#95ceee','#f1fff8']
function pine(p,snow=false){
  const [a,b,c,d,e]=p
  function bough(z,y) {
    return s(0,y,z,
      path(b,'M-51 5 Q-26-23 -12-53 L0-66 13-47 Q20-22 52 4 L34 10 41 22 12 15 -4 27 -27 16 -43 22 -35 9Z',4,a)+
      path(c,'M-48 4 Q-17-23 0-61 L11-45 Q13-19 34-4 L12-8 18 9 -1 3 -15 14 -25 2Z')+
      path(d,'M-37-2 Q-20-16 -3-53 L3-43 -4-27 8-17 -4-18 -10-4 -18-9Z')+
      path(e,snow?'M-38 0 Q-23-21 -4-59 Q0-65 5-59 L34-11 25-17 21-6 5-17 -4-8 -13-18 -21-6Z':'M-27-9 -4-54 -3-36 -12-20 -19-22Z'))
  }
  return oval('#132f32',6,8,48,13)+path('#6c4431','M-12-38 10-31 17 8 8 14 -13 10Z',4,a)+bough(1,-32)+bough(.8,-66)+bough(.56,-98)
}
function crag(crystal) {
  const [dark,mid,hi,gleam]=crystal?['#285685','#449bdd','#95defa','#f0ffff']:['#301d34','#51374b','#94505b','#fa8435']
  return path(mid,'M-35 0 -43-69 -20-133 22-97 45-9 21 7 -14 9Z',5,dark)+
   path(hi,'M-39-67 -20-129 -4-51 -12-4 -28-10Z')+
   path(dark,'M-20-34 -11-46 16-91 42-9 18 6 -11 8Z')+
   path(gleam,'M-21-126 -6-56 -16-47 -15-81 -30-47Z')+
   line(crystal?'M-40-65 -5-42 14-49':'M-40-66 -17-60 -12-42 7-29 12-8',4,gleam)
}
function fern(p){
  return path(p[2],'M-46-31 -16-20 -24-41 -3-14 12-42 15-17 43-26 15-1 -12 4Z',4,p[0])+
    path(p[4],'M-34-25 -7-6 -19-28 -5-13 9-32 3-7 29-19 0-1Z')
}
function thicket(zone,side){
  const palette=zone===0?glade:hoar
  const tree=zone===2?crag(false):pine(palette,zone===1)
  const low=zone===2?crag(false):zone===1?crag(true):fern(glade)
  let art=pale(.42,oval(['#133527','#174560','#261126'][zone],0,22,114,48))
  if (side===0) {
    art+=s(-43,2,1.15,tree)+s(43,14,1.00,zone===1?low:tree)+s(4,49,.90,tree)
    art+=s(-72,39,.76,low)+s(66,51,.69,low)
  } else {
    art+=s(-49,18,.75,tree)+s(24,33,1.45,tree)+s(65,28,.6,low)+s(-31,54,.67,low)
    art+=s(15,62,.48,low)
  }
  if(!zone && !side){
    const fungus=path('#ffe3b2','M-4 0 -3-20 6-20 6 0Z',3,'#442f29')+
       path('#da5b31','M-15-18 Q-4-46 11-30 Q27-14 6-12 L-11-12Z',3,'#612228')+
       oval('#fffbd3',-5,-23,4)+oval('#fffbd3',6,-18,2)
    art+=s(49,57,.81,fungus)+s(68,62,.56,fungus)
  }
  if(zone===2){
    art+=path('#9e3b36','M-78 30 -24 39 -28 55 48 48 84 24 56 62 -34 63 -62 51Z')+
     line('M-65 38 -24 47 -15 56 37 54 72 39',6,'#ffa94a')+
     glint(56,-54,9,'#ff9a3a')+glint(-57,-96,6,'#ffb45d')
  }
  return art
}
const antler=mirror(path('#fff','M-12-24 Q-53-15 -84-78 L-59-59 -67-97 -47-47 -28-36 -38-81 -16-41 -3-37Z')+
  path('#fff','M-23-14 -63-34 -44-9 -25-4 -12 23 -25 51 -6 68 0 65 0 49 -10 44 -3 27 -21-3 -30-7 -19-8Z'))
const iceRose=Array.from({length:6},(_,i)=>tr(`rotate(${i*60})`,path('#fff','M0-104 10-82 6-62 32-77 22-56 6-45 0-23 -5-45 -23-56 -32-77 -6-62 -9-82Z'))).join('')
const bat=mirror(path('#fff','M-6-27 -41-72 -32-42 -78-57 -107-20 -65-28 -59 3 -45-5 -25 41 -19 18 -6 24Z')+
  path('#fff','M-5 40 -15 25 -35 57 -8 48 0 76 0 32Z'))
function crest(i){
  const motif=[antler,iceRose,bat][i]
  const ring=oval('none',0,0,95,95,3,'#fff')+oval('none',0,0,83,83,6,'#fff')
  const stars=Array.from({length:8},(_,k)=>tr(`rotate(${k*45})`,glint(0,-109,9,'#fff'))).join('')
  return pale(.66,ring+stars)+motif+path('#fff','M0-24 12 0 0 28 -12 0Z')
}
function sigil(i){
  const [fill,bevel,rune]=[
    ['#842337','#e3472c','#ffd48b'], ['#234c82','#18abca','#bbfaff'], ['#6c3b22','#db7e18','#fff681'],
  ][i]
  const face=oval(fill,0,0,95,95,6,ink)+oval(bevel,0,0,88,88,3,rune)+oval(fill,0,0,71,71,4,ink)
  const pips=Array.from({length:12},(_,j)=>tr(`rotate(${j*30})`,path(rune,'M-5-79 0-88 5-79 0-72Z'))).join('')
  const north=path(bevel,'M-30-93 -20-112 -9-105 0-123 10-105 20-112 30-93 0-77Z',4,ink)+path(rune,'M-18-100 0-92 19-100 0-82Z')
  const plates=Array.from({length:4},(_,j)=>tr(`rotate(${j*90})`,north)).join('')
  return face+pips+plates
}
// Each keep has one horizon landmark, a low accent and a matching gate.
// These are stencilled beneath the route. No gameplay objects come from them.
const trunk='#33212d'
const windowLight=grad('light','ffffb0 ffa343 c34c23','y')
function cottage(){
  return pale(.44,oval('#133531',-4,78,117,37))+
    s(-73,46,.96,pine(glade))+s(81,56,.84,pine(glade))+
    path('#854832','M-64-12 36-35 70-16 66 71 -11 85 -67 65Z',6,trunk)+
    path('#c47e40','M-10 77 -57 61 -57-14 -26-67 4-10Z',5,trunk)+
    line('M-51 26 -19 37 M-52 48 -35 52 M14 44 58 33 M30 64 61 57',5,'#663433')+
    path('#805043','M27-49 29-95 50-90 47-45Z',5,trunk)+
    path('#b17b59','M20-104 57-98 56-82 21-86Z',5,trunk)+
    path('#233e39','M-84-2 -26-85 41-66 93-1 1 16 -28-41 -68 8Z',7,trunk)+
    path('#3a865c','M-25-78 36-60 81-5 7 5Z')+
    path('#91b85c','M-24-79 38-61 48-49 0-60 -6-48Z')+
    line('M-6-46 21-43 24-48 54-39 M7-21 28-20 35-26 65-21',5,'#21543e')+
    path('#d9aa60','M-82-6 -28-84 -16-66 14 2 0 6 -28-50 -69 1Z',5,trunk)+
    oval(windowLight,-31,-5,10,11,4,trunk)+
    path('#442934','M-46 70 -45 36 Q-36 14 -22 31 L-17 79Z',4,trunk)+oval('#d9ae56',-34,53,3)+
    path(windowLight,'M15 25 51 19 51 48 16 55Z',5,trunk)+
    line('M33 23 34 50 M12 42 55 35',4,'#643530')+
    s(61,85,.89,fern(glade))+s(-76,79,.68,fern(glade))
}
function iceLodge(){
  const shade='#163b60'
  return pale(.32,oval(shade,0,78,116,37))+
    s(63,46,1.1,pine(hoar,true))+s(-80,55,.75,crag(true))+
    line('M-26-12 -23-110',6,shade)+
    path('#3895b6','M-21-108 50-99 32-82 51-71 -21-78Z',5,shade)+
    path('#d1ffff','M-5-98 12-89 -4-84Z')+
    path('#619dce','M-83 58 Q-85-45 -15-50 Q58-49 67 52 Q22 95 -83 58Z',6,shade)+
    path('#a0ddfe','M-78 47 Q-68-42 -22-45 Q19-41 25 50 Q-12 73 -78 47Z')+
    line('M-72 9 Q-9 39 51 8 M-79 33 Q-29 59 58 32 M-42-14 -49 13 M-27 25 -29 44 M-59 40 -59 62',5,'#4981a1')+
    path('#e8fcff','M-78-2 Q-58-60 -15-56 Q27-57 47-10 L21-15 14-3 -13-4 -23-8 -37-2 -42-8Z',5,'#488ab3')+
    path('#458abd','M-17 72 Q-23 12 18 12 Q60 10 64 74 L32 95Z',5,shade)+
    path(windowLight,'M1 76 Q4 26 25 31 Q47 30 47 77 L24 85Z',5,shade)+
    line('M26 35 25 80 M6 55 45 57',5,shade)+
    path('#e2fcff','M-15 42 Q-4-16 49 12 Q71 29 65 49 L51 40 43 56 33 32 15 33 6 52 -2 39Z',4,shade)+
    s(-68,91,.42,crag(true))+s(77,85,.47,crag(true))
}
function kiln(){
  const stone='#392535',seam='#1e1728'
  return pale(.68,oval('#261321',-7,72,115,37))+
    path('#5e3741','M-73 26 -66-63 -46-72 -31-68 -21 21Z',6,seam)+
    path('#ad5151','M-72-62 -41-77 -26-68 -33-42 -71-32Z',6,seam)+
    path('#fc763a','M-62-67 Q-75-85 -60-90 L-54-77 -44-114 Q-26-88 -39-70Z',4,seam)+
    path('#b65b46','M-73 65 -60 13 -4-33 57-14 82 53 45 77 -36 81Z',6,seam)+
    path(stone,'M-62 58 -47 11 20-14 54-2 80 52 36 66 -31 74Z')+
    path('#63354c','M-42-22 -54-54 -30-49 -27-15 12-28 16-59 47-63 41-20 62-42 84-22 59 12 -28 24Z',7,seam)+
    path('#d96742','M-26-2 52-21 49-7 -20 11Z')+
    path(windowLight,'M-23 66 Q-37 7 12 4 Q50 10 41 65Z',6,seam)+
    line('M-9 17 -5 64 M9 10 11 63 M28 21 26 61',6,stone)+
    path('#e46b35','M-33 61 50 57 37 72 59 89 -2 91 20 77 -28 75Z',5,seam)+
    line('M-14 68 32 65 25 76 45 85 15 86',4,'#ffd065')+
    s(-69,87,.49,crag(false))+s(74,76,.43,crag(false))
}
function stump(){
  const cap=path('#f1d19b','M-7 9 -4-35 5-34 9 10Z',5,trunk)+
    path('#cf583a','M-26-32 Q-6-76 21-50 Q41-25 12-24 L-24-23Z',4,trunk)+
    oval('#ffdd96',-9,-43,6)+oval('#ffe6a3',10,-35,4)
  return pale(.53,oval('#1c3b28',-5,48,113,38))+
    s(-59,-5,1.2,fern(glade))+
    path('#744735','M-64 55 -42 17 -46-50 30-58 29 5 60 27 26 27 33 61 -9 40Z',6,trunk)+
    line('M-27-36 -22 19 -34 39 M6-46 6-9 19 36',5,'#402c2b')+
    oval('#d6a060',-8,-55,42,21,6,trunk)+oval('none',-7,-54,25,10,4,'#a45c38')+
    s(-65,45,.71,cap)+s(-84,59,.49,cap)+s(50,23,.99,cap)+s(78,55,.7,cap)+s(-39,70,.94,fern(glade))
}
function drifts(){
  return pale(.35,oval('#256686',-4,45,114,38))+
    tr('translate(-30 35) rotate(-18) scale(.87)',crag(true))+
    tr('translate(18 49) rotate(25) scale(.76)',crag(true))+
    path('#b2dbf3','M-110 43 Q-100 13 -65 30 Q-38 7 -12 30 Q14 9 60 25 Q104 20 107 58 Q45 83 -62 76Z',5,'#356b96')+
    path('#f1ffff','M-101 42 Q-97 20 -65 35 Q-40 17 -9 36 Q24 15 50 33 Q89 15 97 51 L52 44 14 57 -31 41 -58 54Z')+
    s(32,65,.49,crag(true))+s(-34,66,.27,crag(true))+glint(-61,-40,14,'#e9ffff')
}
function vent(){
  return pale(.54,oval('#29172a',1,47,113,39))+
    path('#65384a','M-108 39 -79 1 -56-33 43-49 70-5 105 38 35 67 -54 59Z',7,ink)+
    path('#342035','M-55-12 -34 19 -13-7 33 4 43-28 95 38 29 62 -37 51Z')+
    path('#a44b3a','M-70-18 -35-42 37-48 58-19 12 8 -40 1Z',4,ink)+
    path('#ef6c39','M-54-14 -30-35 29-40 44-23 8-13 22 26 -8 46 24 51 -32 56 -16 33 6 27 -15-8Z')+
    line('M-38-16 -18-27 23-26 -7-13 14 27 -21 46',6,'#ffcb69')+
    glint(39,-70,9,'#ffc254')+glint(-44,-57,11,'#f89935')+glint(-7,-87,7,'#f8c43e')
}
function gate(zone){
  const [base,accent,glow,high]=[
    ['#18354a','#60b994','#06c59b','#d3ffca'],
    ['#203867','#87b4ed','#1da8ff','#deffff'],
    ['#412237','#b65544','#ec5038','#ffd476'],
  ][zone]
  const aura=grad('veil'+zone,['f4ffbf 38f7d3 0a9d94 073d59','ffffff 8efefe 4295f5 1d3666','ffffbc ffa53f db4531 592139'][zone],'r')
  const horns=[
    path('#45705b','M-44-25 Q-96-26 -114-85 L-87-73 -83-105 -66-55 -40-72Z',7,ink)+line('M-90-65 -65-44 -52-49',5,high),
    path('#76c9ff','M-39-17 -103-42 -112-106 -63-84Z',7,ink)+path(high,'M-103-93 -69-77 -59-46Z'),
    path('#9a443f','M-47-4 Q-128-22 -103-112 L-86-71 -34-54Z',7,ink)+path('#ff9a3b','M-101-83 -82-52 -59-43 -73-37Z'),
  ][zone]
  return mirror(horns)+
    path(ebony,'M-92 54 -72-34 Q-68-96 1-96 Q64-92 72-37 L92 59 57 99 -66 99Z',8,ink)+
    path(base,'M-72 78 -54-26 Q-44-76 0-75 Q48-75 53-24 L69 77Z',6,accent)+
    oval(aura,0,7,48,76,7,ink)+
    line('M-3 68 Q-53 38 -26-1 Q-4-23 19-5 Q36 14 10 22 Q-10 25 -6 10 Q-4 3 3 5',12,high)+
    mirror(path(accent,'M-75-47 -48-38 -53 72 -91 68Z',7,ink)+
      path(base,'M-58-25 -72 42 -76 0Z')+path(glow,'M-69-3 -57 20 -69 41 -80 20Z',4,ink))+
    mirror(path(iron,'M-99 68 -60 60 -47 89 -102 93Z',7,ink))+
    path(iron,'M-63 73 62 73 79 104 -78 104Z',7,ink)+line('M-59 91 59 91',5,base)+
    path(gold,'M0-119 36-85 0-52 -36-85Z',7,ink)+path(high,'M0-106 18-85 0-68 -19-85Z',5,base)
}
function prop(zone) {
  if(zone!==2)return s(0,89,1.46,pine(zone===0?glade:hoar,zone===1))
  return s(-44,60,.92,crag(false))+s(21,74,1.31,crag(false))+s(-14,90,.60,crag(false))
}

// A continuous horizon doubles as the chapter card's miniature landscape.
// All three strips are 960 x 96 baked pixels; they sit below the map bank.
function skyline(zone) {
  const [sky,halo,far,mid,shade,rim,hot] = [
    ['427184 75cebb ffd579 f0aa60','#fff9b6','#62ae96','#337a76','#173e4f','#c6ec94','#ffc558'],
    ['203875 5ac4c7 bef2ff 96d1f7','#ecffff','#6999c8','#377fa7','#193961','#f3ffff','#adffff'],
    ['251934 923949 ff9545 d44d2b','#ffd477','#a3464b','#632942','#2b1c37','#ffbc67','#ff8035'],
  ][zone]
  const clip='horizon'+zone
  defs.push('<clipPath id="'+clip+'"><rect width="1536" height="153.6"/></clipPath>')
  let art=path(grad('sky'+zone,sky,'y'),'M0 0 H1536 V154 H0Z')
  for(const x of [852]){
    art+=pale(.17,oval(halo,x,53,55))+pale(.26,oval(halo,x,53,37))+oval(halo,x,53,25)
  }
  if(zone!==2){
    art+=pale(.46,path(halo,'M-20 40 H97 Q124 22 158 38 L235 41 184 47 H65ZM527 30 H642 Q669 8 705 30 L790 33 683 39 H623ZM937 50 H1015 Q1057 19 1098 47 L1240 51 1080 56 H992Z'))
    for(const x of [110,499,634,850,1192,1467]){
      art+=s(x,24,.68,line('M-10-4 0 1 11-4 M16 5 24 8 32 5',2.5,mid))
    }
  }
  const hills=[[-45,70],[84,54],[206,91],[334,39],[440,66],[570,47],[713,71],[793,83],[982,45],[1124,81],[1247,44],[1340,67],[1442,49],[1585,86]]
  for(const [x,y] of hills) {
    const shape=zone===0?'M-145 92 Q-70 6 0 0 Q88 14 142 92Z':'M-162 111 -55 36 -37 42 0 0 84 44 148 111Z'
    art+=at(x,y,path(far,shape))
  }
  if(zone===1){
    for(const [x,y] of [[82,26],[331,36],[423,52],[688,15],[938,34],[1091,55],[1223,28],[1502,17]]) {
      art+=at(x,y,path(mid,'M-138 112 -45 41 -36 44 0 0 32 30 57 29 148 114Z')+
        path('#89bedb','M0 3 -21 74 -53 59 -97 91 -41 42 -34 48Z')+
        path(rim,'M-44 41 -34 42 0-1 32 29 56 29 82 53 29 44 19 32 -14 52 0 15 -35 55Z'))
    }
  }else if(zone===2){
    for(const [x,y] of [[97,27],[294,57],[557,35],[740,56],[955,25],[1174,65],[1377,41]]) {
      art+=at(x,y,pale(.26,oval(hot,0,3,51,34))+
        path(mid,'M-162 115 -70 57 -17 0 13 0 61 55 133 113Z')+
        path(hot,'M-20 1 21-2 51 54 16 23 39 78 2 43 -4 20 -41 69 -24 30 -58 48Z')+
        path(halo,'M-17 2 23-1 25 7 -6 10 -15 18Z')+
        glint(21,-17,6,hot)+glint(-24,-12,3,hot))
    }
  }else{
    art+=path(mid,'M-60 104 Q136 31 252 103 Q396 37 535 85 Q669 36 813 89 Q1018 27 1097 110 Q1265 49 1366 85 Q1438 53 1551 92 V155 H-60Z')
  }
  art+=path(shade,'M-10 112 Q178 91 329 117 Q557 84 720 113 Q896 94 1111 118 Q1363 90 1548 110 V160 H-10Z')
  for(let i=0;i<58;i++) {
    const x=i*28-12, h=1.15+Math.sin(i*2.47)*.48+Math.cos(i*.73)*.39
    const silhouette=zone===2?'M-22 6 -14-18 -11-9 5-37 7-2 20 7Z':'M-18 5 -9-9 -16-9 -5-25 -10-25 0-46 9-25 5-25 16-9 10-9 19 5Z'
    art+=s(x,123,h,path(shade,silhouette))
  }
  for(let x=0;x<1536;x+=27) {
    const sy=136+Math.round(Math.sin(x)*10)
    art+=pale(.6,oval(mid,x,sy,32,2))
  }
  for(let i=0;i<39;i++){
    const x=(i*137)%1536,y=40+(i*29)%93
    art+=pale(.75,glint(x,y,i%3?2:4,zone===2?hot:halo))
  }
  return group('clip-path="url(#'+clip+')"',art)
}

// Original enamel boss cameos. Each matches a live enemy id, including
// the campaign's plague tyrant and the vault's bounty king.
function cameos(){
  const glare=(gem,shade)=>mirror(path(gem,'M-34-5 -6 3 Q-16 25 -31 10Z',5,shade)+oval('#fff',-22,5,4,3))
  const shield=(tone,face)=>oval(ink,0,0,63,63,4)+oval(gold,0,0,60,60,4)+oval(tone,0,0,52,52,4)+
    mirror(path(brass,'M-66-11 -53 1 -67 15 -73 0Z',4))+face
  const ember=mirror(path(ebony,'M-22 4 -62-24 -70-64 -38-42 -8-41Z',6)+path('#c0ff4d','M-64-51 -32-33 -44-23Z'))+
    path(ebony,'M-42-26 0-49 42-26 37 26 0 54 -37 26Z',6)+
    path('#272639','M-35-10 0 1 35-10 30 22 0 43 -32 23Z')+
    mirror(line('M-33-22 -5-7',6,'#8a81a3'))+
    glare(lime,ink)+line('M-26 26 -9 20 -2 29 9 20 23 24',6,'#e8ff65')+
    jewel(0,-34,8,lime)
  const stitched=mirror(path('#789e77','M-35 16 Q-78 25 -53-14 L-26-15Z',5))+
    path('#88a475','M-46-28 Q-22-55 26-43 L48-8 44 27 9 47 -36 38Z',6)+
    path('#d3de9f','M-40-27 Q-23-49 20-40 L14-20 -26-4 -38-11Z')+
    line('M-32-27 13-11 M-19-31 -23-18 M-5-24 -11-13 M6-21 1-9',4,'#38423c')+
    glare(sun,ink)+path(ink,'M-25 26 Q-5 12 33 14 L18 35Z')+
    path(pearl,'M-10 31 -2 14 7 32Z')+jewel(41,-29,8,lime)
  const wyrmFace=mirror(path(gold,'M-14-19 -57-71 -26-63 -5-45Z',5)+
    path(ice,'M-32 28 -69-27 -35-13 -39-30 -15 2Z',5))+
    path('#2d7ccd','M-45-18 -11-48 21-43 43-14 32 30 0 49 -32 30Z',6)+
    path('#77dafe','M-39-17 -13-42 16-39 0-16 -18-20Z')+
    glare(ice,'#122448')+
    path('#3ca5ed','M-29 15 0 7 30 15 28 33 -26 33Z',4)+
    mirror(oval(ink,-12,20,4,5)+path('#fff','M-29 28 -10 33 -19 50Z',4))+
    path(gold,'M0-59 11-37 0-15 -11-37Z',4)
  const monarch=mirror(path('#305199','M-43-19 -63 34 -26 46 -11-25Z',5))+
    oval('#0c1c37',0,3,39,42,5)+glare(ice,'#2a5476')+
    path(iron,'M-48-6 -60-54 -29-35 -24-62 -6-38 0-70 18-38 38-57 36-27 59-42 46-6 0-13Z',5)+
    mirror(path(iron,'M-45-9 -32-7 -19 21 -2 15 -7 43 -42 22Z',5))+
    path(ice,'M0-48 16-26 0-5 -16-26Z',4)+jewel(0,39,9,ice)
  const bounty=mirror(path('#77af37','M-31 24 -69-16 -36-9Z',6))+
    path('#92d33d','M-44-15 -15-33 39-17 37 29 -11 46 -37 26Z',6)+
    glare(sun,'#1f3920')+path(pearl,'M-30 17 31 16 Q9 52 -30 17Z',4)+
    line('M-10 19 -4 29 M8 19 10 29',3,'#804833')+
    path(gold,'M-44-13 -56-63 -32-46 -21-69 0-46 22-68 33-40 54-58 43-11Z',6)+
    jewel(2,-26,11,ruby)
  return [shield('#614371',ember),shield('#4a512e',stitched),shield('#1f447a',wyrmFace),shield('#51276d',monarch),shield('#a52e45',bounty)]
}

// The parchment route diagrams are schematic, not an alternate input map.
function route(zone) {
  const road=['#347461','#3478a1','#a24635'][zone],rim='#6e4834'
  const d=[
    'M-89-43 H89 V43 H-89Z',
    'M-101-43 H-16 V43 H-101Z M16-43 H101 V43 H16Z M-16 0 H16',
    'M-109-40 H-51 V40 H-109Z M-29-40 H29 V40 H-29Z M51-40 H109 V40 H51Z M-51 0 H-29 M29 0 H109',
  ][zone]
  const pads=[ [[-63,-20],[63,-20],[-63,20],[63,20]], [[-82,-20],[-35,-20],[35,-20],[82,-20],[0,-23],[0,23]], [[-93,-20],[-67,-20],[-12,-20],[12,-20],[73,-20],[91,20],[-40,-19],[40,-19]] ]
  const gates=[ [[-89,-43]], [[-101,-43],[101,-43]], [[-109,-40],[-29,-40],[-109,40]] ]
  const marks=pads[zone].map(([x,y])=>s(x,y,[1,.83,.73][zone],path(gold,'M0-10 10 0 0 10 -10 0Z',3,rim))).join('')
  return at(0,3,line(d,17,rim)+line(d,11,'#ffdc9b')+line(d,6,road)+marks+
    gates[zone].map(([x,y])=>at(x,y,oval(ink,0,0,11)+oval(road,0,0,8)+glint(0,0,5))).join(''))
}

// Two horizontal banks of 3 chapters by 4 rows, at 160 px per tile.
function worldArt(){
  let sheet=''
  for(let i=0;i<3;i++){
    const x=128+i*256
    sheet+=at(x,168,thicket(i,0))+s(x,424,.96,thicket(i,1))+at(x,640,crest(i))+s(x,896,.95,sigil(i))
    sheet+=s(x+768,128,.95,[cottage,iceLodge,kiln][i]())+at(x+768,384,[stump,drifts,vent][i]())
    sheet+=s(x+768,640,.96,gate(i))+at(x+768,896,prop(i))
  }
  for (let zone=0;zone<3;zone++){
    sheet+=at(0,1024+zone*153.6,skyline(zone))
    sheet+=at(896+zone*256,1561.6,route(zone))
  }
  for(const [i,cameo] of cameos().entries())sheet+=s(76.8+i*153.6,1561.6,.94,cameo)
  return sheet
}
function render(name,w,h,art,ratio=1) {
  const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${w*ratio}" height="${h*ratio}" viewBox="0 0 ${w} ${h}" stroke-linejoin="round" stroke-linecap="round"><defs>${defs.join('')}</defs>${art}</svg>`
  const file=join(dir,name.split('/').at(-1)+'.svg')
  writeFileSync(file,svg)
  execFileSync('inkscape',[file,'--export-filename='+join(output,name+'.png'),'--export-png-color-mode=RGBA_8'],{stdio:'pipe'})
}
try {
  let atlas=''
  for(const [i,{name,bottom,head}] of designs.entries()){
    render('sprites/towers/tower_'+name,192,192,at(96,132,bottom+head),.5)
    const x=96+(i%6)*192,y=132+Math.floor(i/6)*384
    atlas+=at(x,y,bottom)+at(x,y+192,head)
  }
  for(const [i,shape] of shots.entries()) atlas+=at(96+i*192,864,shape)
  for (const [column,variants] of paths.entries()) {
    for (const [row,crest] of variants.entries()) atlas+=at(96+column*192,(5+row)*192+79,crest)
  }
  render('sprites/towers/armory',1152,1344,atlas,.75)
  render('maps/reliquary',1536,1638.4,worldArt(),.625)
} finally {
  rmSync(dir,{recursive:true,force:true})
}
