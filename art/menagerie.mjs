// Emerald Loop • The Gilded Menagerie. Editable cut-paper rigs, not reskins.
// Run: node art/menagerie.mjs  (Node + Inkscape). No source image reads.
// 112 x 112 stage, origin at centre; soles at y=45. 144 px export for zoom.
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'

const folder = fileURLToPath(new URL('../assets/sprites/enemies/', import.meta.url))
const ink='#241d2a', ivory='#fff8cf', defs=[]
const path=(c,d,w=0,edge=ink)=>`<path d="${d}" fill="${c}" stroke="${w?edge:'none'}" stroke-width="${w}"/>`
const line=(d,w=2,c=ink)=>path('none',d,w,c)
const oval=(c,x,y,a,b=a,w=0)=>`<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${c}" stroke="${w?ink:'none'}" stroke-width="${w}"/>`
const pose=(x,y,r,art,sx=1,sy=sx)=>`<g transform="translate(${x} ${y}) rotate(${r}) scale(${sx} ${sy})">${art}</g>`
const pair=f=>f(-1)+f(1)
const copies=(n,f)=>Array.from({length:n},(_,i)=>f(i)).join('')
function grad(id, colors, rad=false) {
  const type=rad?'radialGradient':'linearGradient'
  const stops=colors.split(' ').map((hex,i,all)=>`<stop offset="${i/(all.length-1)}" stop-color="#${hex}"/>`).join('')
  defs.push(`<${type} id="${id}" ${rad?'cx=".33" cy=".23" r=".82"':'x1=".2" y1="0" x2=".5" y2="1"'}>${stops}</${type}>`)
  return 'url(#'+id+')'
}
const gold=grad('gold','ffffb7 ffc23c c9641c'), brass=grad('brass','d58843 a45529 66313b')
const iron=grad('iron','f2ffff acc2d6 55618b'), basalt=grad('stone','746982 47425c 2c263f')
const lime=grad('lime','ffffb9 c2fa3d 30c045 006658',true), ice=grad('ice','ffffff 7efaff 1cc4ff 3556bf',true)
const ruby=grad('ruby','fff291 ff363c b7103d',true), red=grad('red','fa5930 c81937 77153b')
const azure=grad('blue','92ffff 42b1ff 2057a6'), silk=grad('silk','aa67cf 602d87 301f61')
const moss=grad('moss','eced97 b0c673 5c9059'), leather=grad('hide','f3b858 c3823f 753d29')
const gnome=grad('gnome','c6fc57 7bc733 2d8839')
const star=(x,y,r,c=ivory)=>pose(x,y,0,path(c,'M0-8 2-2 7 0 2 2 0 8-2 2-7 0-2-2Z'),r/8)
const crystal=(x,y,r,c=ice)=>pose(x,y,0,path(c,'M0-9 6-1 0 9-6-1Z',2)+path('#fff','M0-7 0 0-4-1Z'),r/9)
const medallion=(x,y,r,c)=>oval(gold,x,y,r,r,2)+oval(c,x,y,r*.68,r*.68,1.3)+oval('#fff',x-r*.18,y-r*.28,r*.17)
const eyes=(color,shut=false)=>pair(s=>pose(s*7,0,0,shut?line('M-4 1 3-1',2.6,color==='#89ffff'?'#999cbf':ink):path(color,'M-5-1 5-5 Q5 9-5 2Z',2)+oval(ink,-1,1,1.45,2.1),s,1))
const boot=(c)=>path(c,'M-8-18 H6 L9-3 Q14 2 8 4 H-9Z',2.6)+path(ink,'M-9 0 Q-1 2 11-1 L9 4H-9Z')
const fist=c=>oval(c,0,0,10,9,2.5)+line('M-5 1-4 6M0 1 1 7M5 0 6 5',1.7)
// Time curves for anticipation, release, follow-through, and a two-beat fall.
// Drop controls vertical folding; scatter controls parts falling free after impact.
function keys(action,i){
  const dead=action==='death', walk=action==='walk'
  const wind=action==='cast'?[.26,.74,1,.88,.53,.10][i]:0
  const fall=dead?[0,.05,.32,.78,1,.94][i]:0
  const scatter=dead?[0,.23,.49,.72,.88,1][i]:0
  const stride=walk?Math.cos(i*Math.PI/3):0
  const hop=walk?Math.sin(2*i*Math.PI/3):0
  return {i,dead,wind,fall,scatter,stride,hop,shut:dead&&i>1}
}

// The plague sovereign carries his own bubbling reliquary. Stitches, bronze
// boiler, asymmetrical gauntlet and hinged tongs share no parts with the mob.
function tyrant({i,dead,wind:w,fall:f,scatter:q,stride:l,hop:h,shut}){
  const bellows=path(basalt,'M-13 12V-19Q-12-26 1-26T13-17V15Z',3)
    +path(lime,'M-10-15Q-4-18 10-15V7Q4 12-10 7Z',2)
    +line('M-6-11V2',2.7,'#f6ffaf')
    +path(brass,'M-14-18V-22Q0-27 14-22V-18Z M-15 6Q0 10 15 6V14H-15Z',2)
    +path(gold,'M-7-23V-29H5V-23Z',2)
    +oval(lime,2,-6+(i%3)*2,3,3,1)
  const muzzle=path(ink,'M-10 1 Q1 5 12 2 L9 9H-9Z')
    +path(ivory,'M-8 8-11 0-4 8Z M5 9 11 0 10 9Z',1.4)
  const face=path(moss,'M-17-3 Q-17-19-6-20 L7-19 Q17-18 16-3 L13 12-2 15-15 10Z',3)
    +path('#818d52','M-14 0-5 4 0 12-13 9Z')
    +path(brass,'M-18-10-21-5-20 3-15 4Z',2)
    +line('M-14-13 8-7 M-9-15-11-9 M-2-13-4-7 M5-11 3-5',1.75)
    +pose(1,-2,0,eyes('#fff576',shut))+muzzle
    +medallion(12,-13,5.2,lime)
    +path(gold,'M-10-18-14-27-5-23 0-30 4-23 10-26 9-19Z',2)
  const chest=path(moss,'M-22-16 Q-29-1-26 10L-18 28 16 28 Q29 22 27 4L20-17Z',3)
    +path('#64884f','M-19-8Q-15 12 25 10L19 24H-18Z')
    +path(red,'M-23-15Q-9 7 23-12L24-5Q6 10-22-5Z',2)
    +line('M-10-2 17 14M0 0-4 6M6 4 2 10M12 8 8 14',2)
    +path(brass,'M-25 12Q0 22 26 12L23 24Q0 33-23 24Z',2.6)+medallion(7,21,7,lime)
  const claw=path(iron,'M-9-3-14 7-10 17-5 19-7 7 0 3 7 7 5 20 10 17 13 7 9-3Z',2.4)
    +oval(brass,0,-3,10,8,2.3)+medallion(0,-3,5,lime)
  const gauntlet=path(basalt,'M-13-10-6-18 9-14 13-4 12 8 4 13-11 9Z',2.6)
    +path(iron,'M-10-9-17-20-4-14Z M-2-14 4-23 7-12Z',2)
    +path(brass,'M-13-10Q0-5 13-9V-1Q2 4-14-2Z',2)
    +line('M-8 4-8 9 M-1 5-1 11 M6 4 6 10',2.1)
    +medallion(-1,-5,6,lime)
  let art=pair(s=>pose(14*s+6*l*s+9*s*f,40-4*Math.max(0,l*s),-s*6-13*f*s,boot(basalt)))
  art+=pose(-28+9*q,-10+15*f+2*h,-13-37*q,bellows)
  art+=pose(28+2*f,-3+8*f,5-23*w,oval(moss,0,0,12,14,2.6))
  art+=pose(1+2*l,1-w*4+18*f+2*h,-3*l-14*f,chest,1,.99-.25*f)
  art+=pose(9+3*l-13*q,-13-5*w+37*f+2*h,-5*l-8*w-38*q,face,.97)
  art+=pose(30+2*l,7-25*w+6*l+16*f,12-94*w+30*q,claw)
  art+=pose(-29-2*l+9*q,9+6*l-24*w+22*f,7-17*l+54*w-56*q,gauntlet)
  if (w>0 || (dead&&i>0)){
    const spark=dead?Math.sin(q*3):w
    art+=copies(5,k=>pose(-39+k*7+4*Math.cos(k+i),-23-(k*13+7*i)%25,0,oval(lime,0,0,4.2,4.2,1.7)+star(-1,-1,2.5),spark*(k%2?.75:1)))
  }
  return art
}

// The bounty king tosses a coin shower. His crown tumbles separately from
// the purse; the dropped coins are part of the paper cutout, never pickups.
function bounty({i,dead,wind:w,fall:f,scatter:q,shut}){
  const purse=path(leather,'M-15-19Q-30-5-22 11 Q-15 25 11 21 Q30 16 18-10 L12-19Z',3)
    +path('#9d5a2a','M-22 2 Q-10 17 16 9 L12 18 Q-15 24-22 2')
    +path('#a8642f','M-13-3 0-7 4 4-9 9Z',1.8)
    +path(red,'M-15-23H16V-17H-15Z',2.5)
    +copies(5,k=>oval(k%2?gold:[ruby,gnome,gold][k/2],-11+5*k,-25-k%2*5,4.7,4,1.6))
  const crown=path(gold,'M-16 0-19-18-9-11 0-20 8-11 17-17 14 0Z',2.6)
    +medallion(0,-6,5,ruby)+pair(s=>oval(ice,10*s,-5,2.6,2.6,1.2))
  const face=path(gnome,'M-15-9-25-13-16 1-13 9Q-5 18 10 13L15 2 23-11 13-8 10-14H-13Z',2.6)
    +pose(1,-4,0,eyes('#fff666',shut))
    +path(ivory,shut?'M-9 7Q4 3 12 8 Q2 8-9 10Z':'M-9 3Q2 6 13 2 Q6 21-9 3Z',1.8)
    +line('M5 6 4 10',1.2)
  const body=path(red,'M-16-13Q-21-1-18 18H18L14-14Z',2.6)
    +path(ivory,'M-5-9H2V16H-5Z',1.3)
    +path(gold,'M-19 9H17V16H-18Z',2)
  const staff=path(gold,'M-3-10V24H2V-10Z',2)
    +medallion(0,-13,7,ruby)+oval(gnome,0,0,6,6,2.1)
  let art=pair(s=>pose(8+s*(10+12*f),39-2*s,-s*(5+40*f),boot('#793965')+oval(red,1,1,9,5,2),.85))
  art+=pose(-22,1+20*f+5*w,3-24*w-19*q,purse,.94)
  art+=pose(12-7*q,6+22*f,3+23*q,body,1,.99-.28*f)
  art+=pose(11-3*w-12*q,-13-8*w+37*f,2+9*w+41*q,face)
  art+=pose(11-3*w+16*q,-23-7*w-11*Math.sin(q*3.14)+54*q*q,6+9*w+69*q,crown,.94)
  art+=pose(34-7*w-6*q,3-24*w+25*f,-8+44*w-82*q,staff,.92)
  art+=pose(-6-8*w-8*q,-5-13*w+33*f,5+44*w,fist(gnome),.79)
  if(w||q) art+=copies(5,k=>{
    const x=-43+k*13, y=dead?34-10*Math.sin(Math.PI*q+k*.45):-8-w*(25+(k%3)*8)
    return pose(x,y,i*18+k*25,oval(gold,0,0,4,6,1.5)+star(0,0,3),(.4+.6*(k%2))*Math.max(q,w),Math.max(q,w))
  })
  return art
}

// Ice monarch. The outstretched sceptre releases a radial rosette; on defeat
// the disc cracks, cape collapses, crown spins and the sceptre leaves the hand.
function lich({i,wind:w,fall:f,scatter:q,shut}){
  const mantle=path(silk,'M-22-23-31 20-6 16 6 24 28 19 21-26Z',3)
    +line('M-22 15-17-6M19 11 14-5',2.7,'#ad7bea')
    +path(basalt,'M-19-11Q-10 2-16 18H16Q12-1 18-10L14-19H-13Z',2.6)
    +path(azure,'M-7-11-5 22 3 27 8-10Z',2)
    +pair(s=>pose(18*s,-15,0,path(iron,'M-12-3 7-9 12 1 7 8-8 6Z',2.4)+path('#edffff','M3-6 8 0-6 3Z'),s,1))
    +path(iron,'M-18 0Q1 5 18 0L15 9Q3 12-16 9Z',2.4)
    +crystal(1,5,8)
  const crown=path(iron,'M-15 3-20-14-9-9-5-18 0-11 5-20 10-9 18-13 15 3Z',2.6)
    +path('#434466','M-15-4-3 0 6-5 14-4 14 1H-15Z')+crystal(3,-5,7)
  const face=path('#252039','M-14-10Q-15 8 0 12Q15 11 13-10Z',2.6)
    +eyes('#89ffff',shut)
    +path(iron,'M-16-8-13 9-5 13-11 1-11-5H11V5L5 13 14 9 16-9Z',1.8)
  const sceptre=path(iron,'M-2-27-2 27H3V-27Z',2.3)
    +path(iron,'M0-14-12-27-5-25 0-35 6-25 11-27Z',2)
    +oval(ice,0,-24,7,7,2)+star(-1,-25,5)+fist(iron)
  let art=oval(ice,0,39,29-12*q,7-4*q,2.7)
    +pair(s=>crystal(17*s+9*s*q,39-16*q*(1-q),6-3*q))
  art+=pose(4,9+20*f-5*w,-6*w-10*q,mantle,1+.17*f,1-.39*f)
  art+=pose(5,-14-4*w+41*f,-6*w+12*q,face)
  art+=pose(5-21*q,-22-3*w+48*q*q-9*Math.sin(q*Math.PI),-6*w-50*q,crown,.94)
  art+=pose(-24-6*w+15*q,-1-8*w+28*f,-6-16*w-86*q,sceptre,.92)
  const x=31-3*w-2*q,y=-1-13*w+31*f
  art+=pose(x,y,21+36*w,fist(iron),.91)
  if(w>0) art+=pose(x,y-9,33*i,copies(6,k=>pose(0,0,k*60,crystal(0,-13,7.8))),w)
  art+=crystal(x,y-9,8+4*w)
  if(q>0) art+=copies(5,k=>crystal(-35+18*k,13+4*(k%3)+21*q,7-4*q))
  return art
}

// Folding glacial sails and an articulated jaw with a fan of icy breath.
function wyrm({i,wind:w,fall:f,scatter:q,shut}){
  const wing=path(azure,'M0-5 30-34 41-34 32-24 34 12 0 8Z',2.8)
    +path('#daffff','M2-1 31-25 32 10 26 7 17 9Z',1.9)
    +path('#91dded','M2 0 27-19 12 3 20-2 24 6 18 5Z')
    +line('M27-22 18 8 M29-22 27 6',1.8,'#fff')
    +path(gold,'M22-25 22-39 29-30Z',2)
  const head=path(gold,'M-14-1-29-24-9-14-4-11-6-25 2-15 13-23 8-6Z',2.2)
    +path(azure,'M-15-10Q-5-18 10-12 L14 0 20 0 21 8 10 8Q-11 16-18 5Z',2.6)
    +pose(2,-4,0,eyes('#fff98a',shut))
    +path('#2272c4','M6 1 20-1 22 7H5Z',2)+oval(ink,18,3,1.5)
    +path(ivory,'M7 7 11 15 13 7Z M15 7 17 13 20 7Z',1.2)
  const chest=oval(azure,0,0,17,21,2.6)
    +path('#a2f2ff','M7-16 Q-6-8 3 16L12 14 17-3Z',1.8)
    +line('M0-6 14-8M0 2H16 M3 10H12',1.6,'#25588f')
    +pair(s=>pose(s*11,15,6*s+19*w*s,oval(azure,0,0,7,14,2.3)+path(ivory,'M-3 11 2 15 4 10Z',1.3)))
  let art=path(azure,`M-11 ${16+18*f} Q-31 ${16+16*f}-37 39L-29 41Q-18 ${24+11*f} 1 ${28+10*f}Z`,2.6)
    +path(ice,'M-43 34-29 37-37 46Z',2)
  art+=pair(s=>pose(8*s,-1+19*f,s*(-7*w+21*q),wing,.94*s,1-.65*f))
  art+=pose(0,11-4*w+14*f,-8*w+52*f,chest,1,.99-.22*f)
  art+=pair(s=>pose(13*s,6-9*w+26*f,s*16,fist(azure),.64))
  const x=6+6*w+7*q,y=-13-9*w+40*f
  art+=pose(x,y+6,5+20*w,path(azure,'M-5-2Q4 0 20 0L18 6 0 8Z',2))
  art+=pose(x,y,-14*w+31*q,head)
  if(w>0) art+=pose(x+17,y+8,28,path('#ddfeff','M0 0 18-6 12-1 26 2 5 6Z',1.3,'#4688bf')+
    star(19,-5,5)+crystal(23,6,6)+star(9,9,4),w)
  if(q>0) art+=pair(s=>pose(s*35,10+26*q,s*30,crystal(0,0,9),1-q*.45))
  return art
}

// Companion to the shipped infernal_roar.png (the cast strip is NOT redrawn).
// Rubble breaks off the shoulders; the bright green core detaches and rises.
function infernal({i,fall:f,scatter:q,shut}){
  const face=path(basalt,'M-14-5-25-20-5-11 8-11 22-19 14-4 12 12-9 13Z',2.8)
    +path('#938ba0','M-16-13-2-7 14-13 10-7 0-3-12-7Z')
    +eyes('#c2ff51',shut)+line('M-7 7-2 4 4 8 8 5',2.5,'#e2ff6c')
  const torso=path(basalt,'M-25-22Q-30-8-15 12 H14 Q29-7 26-22Z',3)
    +line('M-14 10-7-1-15-10 M17 9 10 1 14-11',3,'#f8f379')
    +path(ink,'M-10-12 1 5 12-12Z')
  const wrist=oval(basalt,0,-13,13,16,2.5)+fist(basalt)+line('M-5-3 5 3',2.5,'#fff280')
  let art=pair(s=>pose(s*(14+5*q),39,s*(2+45*q),boot(basalt),1.1,1.25))
  art+=pose(2,6+26*f,-13*q,torso,1,1-.31*f)
  art+=pair(s=>pose(s*(29+5*q),9-15*Math.sin(q*Math.PI)+25*f,-s*42*q,wrist,.98))
  art+=pose(2-11*q,-18+44*f,-51*q,face)
  art+=pose(2+12*q,-1-20*q,70*q,crystal(0,0,13,lime)+star(-2,-4,6),1-.52*q)
  if(i>0) art+=copies(7,k=>pose(-43+13*k,21-(k%3)*17+16*q+5*Math.sin(k+i),k*30+i*19,
    path(basalt,'M-5-4H5L2 5-4 3Z',1.3)+line('M-3-1 2 2',1.6,'#d8ff39'),Math.sin(q*Math.PI)*.85))
  return art
}

function render(name, action, rig) {
  const cells=copies(6,i=>pose(56+i*112,56,0,rig(keys(action,i))))
  const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="864" height="144" viewBox="0 0 672 112" stroke-linejoin="round" stroke-linecap="round"><defs>${defs.join('')}</defs>${cells}</svg>`
  execFileSync('inkscape',['--pipe','--export-filename='+folder+name+'_'+action+'.png','--export-png-color-mode=RGBA_8'],{input:svg,stdio:'pipe'})
}
render('boss_abom','walk',tyrant)
for (const [name,rig] of Object.entries({boss_abom:tyrant,goblin_bounty:bounty,boss_lich_lord:lich,boss_frost_wyrm:wyrm,infernal})){
  if (rig!==infernal) render(name,'cast',rig)
  render(name,'death',rig)
}
