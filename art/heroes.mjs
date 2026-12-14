// 翡翠回环 • 丹青英雄谱。Original vector masters, 256 units, feet near y=222.
// node art/heroes.mjs [directory for editable SVGs]  (Inkscape 1.4)
import {execFileSync} from 'node:child_process'
import {writeFileSync,mkdtempSync,rmSync,mkdirSync} from 'node:fs'
import {fileURLToPath} from 'node:url'
import {tmpdir} from 'node:os'
import {join} from 'node:path'

const out=fileURLToPath(new URL('../assets/sprites/heroes/',import.meta.url))
const ink='#291932', plum='#612536', white='#fffbe4', honey='#ffd979'
const defs=[]
function paint(name,values,type='y') {
  const tag=type==='r'?'radialGradient':'linearGradient'
  const axis=type==='r'?'cx=".35" cy=".23" r=".76"':type==='x'?'':'x2=".16" y2="1"'
  const stops=values.split(' ').map((c,i,a)=>'<stop offset="'+i/(a.length-1)+'" stop-color="#'+c+'"/>').join('')
  defs.push('<'+tag+' id="'+name+'" '+axis+'>'+stops+'</'+tag+'>')
  return 'url(#'+name+')'
}
const gold=paint('gold','fff9ad ffd44f e89126 a24224')
const gilt=paint('gilt','b34a28 ffbc39 fffeaf ffbd34 b94a25','x')
const silver=paint('silver','fcfff9 d7ffff 98cce6 6477aa')
const ebony=paint('ebony','5b5068 36344b 25162f')
const silk=paint('silk','ffffff fffbea d0e6f6 879ece')
const garnet=paint('garnet','ff9147 ff4437 c22038 771839')
const ruby=paint('ruby','ffffff ffea76 ff5553 9d0b38','r')
const star=paint('star','ffffff d3ffff 20faff 379dfb 2e3489','r')
const jade=paint('jade','ffffff f6ff93 91ff4a 09b870 096e66','r')
const amethyst=paint('amethyst','fffedc f5b7ff be58ff 671bb0','r')
const lake=paint('lake','0494ff 2761cc 323580 211d55')
const violet=paint('violet','d080ff 9245cf 54237f 29184e')
const sun=paint('sun','ffdea1 f6975d c24b46')
const bronze=paint('bronze','ffc071 f39554 b54731')
const mint=paint('mint','bdffef 54dcd8 207885 13475b')
const olive=paint('olive','e4f972 a3cc3b 63932e 3e5329')
const attrs=(f,w,c)=>' fill="'+f+'" stroke-width="'+w+'" stroke="'+(w?c:'none')+'"'
const p=(f,d,w=0,c=ink)=>'<path d="'+d+'"'+attrs(f,w,c)+'/>'
const l=(d,w=2,c=ink)=>p('none',d,w,c)
const o=(f,x,y,r,h=r,w=0,c=ink)=>'<ellipse cx="'+x+'" cy="'+y+'" rx="'+r+'" ry="'+h+'"'+attrs(f,w,c)+'/>'
const group=(s,v)=>'<g '+s+'>'+v+'</g>'
const tr=(t,s)=>group('transform="'+t+'"',s)
const fade=(k,s)=>group('opacity="'+k+'"',s)
const at=(x,y,s,z=1,a=0)=>tr('translate('+x+' '+y+') rotate('+a+') scale('+z+')',s)
const rot=(x,y,a,s)=>tr('rotate('+[a,x,y].join(' ')+')',s)
const pair=(s,c=0)=>s+tr('translate('+2*c+' 0) scale(-1 1)',s)
const seq=(n,f)=>Array.from({length:n},(_,i)=>f(i)).join('')
const glint=(x,y,r,c=white)=>at(x,y,p(c,'M0-12Q1-1 10 0 Q1 1 0 12 Q-1 1-10 0 Q-1-1 0-12Z'),r/10)
const gem=(x,y,r,f)=>o(gold,x,y,r+3,r+3,2)+o(f,x,y,r,r,1.5,plum)+o('#fff',x-r*.25,y-r*.39,r*.25)
const diamond=(x,y,r,f)=>at(x,y,p(gold,'M0-14 11 0 0 14-11 0Z',2)+p(f,'M0-9 6 0 0 9-6 0Z')+p('#fff','M0-9 0 0-6 0Z'),r/10)
const clouds=(x,y,k,c)=>at(x,y,l('M-21 6H8 C27 6 23-6 16-4 C14-17-4-16-5-5 Q-19-9-19 1 H5 C13 1 10-8 4-4 M13 10H-7',2,c),k)
const tassel=(x,y,a,f)=>at(x,y,l('M0 0V11',2,gold)+p(f,'M0 9Q-7 13-7 32L-2 29 0 34 5 28 7 29 Q5 13 0 9Z',1.5)+l('M-3 15V26 M2 16V22',1,honey)+o(gold,0,10,4,4,1),1,a)

// A broken cloud disc floating above the original coloured pedestal. Keep corners clear.
function dais(tint,gemstone) {
  return fade(.85,o(tint,128,130,103,103,3,gold))+
    fade(.46,o('none',128,130,97,97,1.3,white)+
      seq(18,i=>rot(128,130,i*20,p(white,'M128 36L131 44 128 53 125 44Z')))+
      pair(clouds(50,89,.87,honey)+clouds(47,157,1.25,honey),128))+
    o(ink,128,221,100,23,4)+o(gold,128,220,98,21,2)+
    o(tint,128,218,94,19,2)+o(gemstone,128,217,85,15,1.3,honey)+
    fade(.68,o(ink,125,216,65,10))+glint(47,224,5)+glint(204,227,4)
}
const glove=(x,y,skin)=>at(x,y,o(skin,0,0,12,11,3)+l('M-6-6Q-1-10 4-7',2,white)+l('M3 2L4 6 M7-1 8 2',1.2,plum))
function boots(stride,f,gemstone) {
  function foot(x,d,sign){
    return at(x+sign*d*.75,210-Math.max(0,-d)*.75,
      p(f,'M-12-23H10L12-6 Q26 0 18 10 Q7 15-13 10 L-15 4Z',4)+
      p(ebony,'M-13 1Q-6 6 2 0 Q11-9 18 1L20 7 Q6 14-13 9Z',2)+
      l('M-12 8Q9 12 18 6 M-11-13 10-10',3,gold)+diamond(-5,-10,5,gemstone),1,-d)
  }
  return foot(153,-stride,1)+foot(102,stride,1)
}
const cuff=(x,y,rot,f)=>at(x,y,p(gold,'M-7-17L7-14 8 14-6 17 Q-11 0-7-17Z',2)+l('M-4-13Q-7 0-3 11',1.4,white)+diamond(0,0,6,f),1,rot)
const starWheel=(x,y,r,a,f,n)=>at(x,y,o('none',0,0,39,39,2,honey)+o('none',0,0,33,33,2,white)+
  seq(n,i=>rot(0,0,i*360/n,diamond(0,-39,7,f)+l('M-9-31L0-17 9-31',1.5,honey))),r/42,a)

function mageHead(q){
  const brim=p(lake,'M74 81Q62 62 77 45 L71 36 Q105 31 117 14 Q156 14 173 40 L199 75Z',4)+
    p('#5acaff','M79 40Q106 35 118 18Q151 17 167 42L138 29Q113 53 79 40Z')+
    p('#1a315f','M75 47Q114 59 147 32Q128 57 86 68Z')+
    l('M83 44Q119 44 130 31 M144 24Q160 30 165 37',2,'#a3ffff')+
    at(148,43,p(gold,'M4-12Q-12-3 4 11 C-17 12-18-12 4-12Z')+glint(4,-1,6))+
    clouds(107,56,.53,honey)+
    p(gilt,'M75 62Q139 69 181 52L194 71Q146 87 74 77Z',2.5)+
    p(lake,'M45 74Q83 89 166 73Q212 66 229 54 Q229 90 132 96Q47 100 45 74Z',4)+
    l('M47 76Q91 94 175 72Q215 64 227 56',3,gold)+
    diamond(144,68,15,star)+gem(177,62,4,star)+glint(137,62,7)
  const face=p(sun,'M88 83Q81 121 107 129L153 136Q185 126 182 81Z',3)+
    p(silk,'M91 84 Q77 110 91 117L82 120Q81 130 98 129 L105 107 114 85Z',2.6)+
    o('#ec8159',117,116,11,4)+o('#ec8159',173,113,8,4)+
    l('M132 106Q142 101 151 105 M103 104L95 100',3)+
    [121,163].map(x=>at(x,106,o('#254583',0,0,14,15,3)+o(star,1,0,11,12)+
      (q.focus?l('M-6 2 5-1',3):o('#143061',4,1,4,8)+o('#fff',5,-2,2))+
      l('M-8-1Q-7-8 0-9',2,'#fff'))).join('')+
    at(142,97,p(silk,'M-5 0Q-21-14-42-7Q-32 6-8 6Z M4 0Q18-14 39-9Q33 4 7 6Z',2))+
    rot(135,119,q.hair,
      p(silk,'M94 108 Q101 125 131 122 L146 116 Q164 126 182 109 Q181 145 158 153L166 154Q150 174 113 180L122 168Q88 173 71 139Q87 145 96 140Q85 129 94 108Z',3.5)+
      p('#fffef3','M96 131Q120 156 173 131Q166 147 147 152L153 152Q138 163 109 163L122 158Q100 156 96 131Z')+
      l('M141 140Q136 151 118 153 M160 139Q152 151 141 154 M98 147Q102 151 108 152',1.5,'#99a6ce'))+
    o(plum,145,130,8,q.focus?6:3)+
    at(144,120,p(silk,'M0 2 Q-13-7-24 1 Q-33 8-40 2Q-32 20-7 10L0 6 Q22 19 36 1 Q27 7 19 0 Q12-6 0 2Z',2.4))+
    o(sun,144,117,8,6,1.5,plum)+o(white,142,115,3,1.5)
  return face+brim
}
const mageStaff=p(gilt,'M-4-79L6-79 5 53 0 62-5 53Z',3)+l('M0-62V45',1.5,white)+
  p(gold,'M-6-75Q-33-90-18-116L-11-91 0-85 16-96 22-118Q31-89 6-75L5-64-6-64Z',3)+
  diamond(0,-101,17,star)+diamond(0,-70,7,ruby)+
  p('#6a3141','M-6-24H6V19H-6Z',2)+seq(4,i=>l('M-5 '+(-21+i*11)+'l10 6',2,honey))+
  glint(-7,-108,9)+tassel(-11,-82,17,garnet)
function mage(q){
  const {arm,raise,step,bob,tilt,energy,ult}=q
  const robe=rot(118,145,tilt*-.65,
    p(lake,'M81 127Q115 116 156 135L179 207Q153 201 138 211L104 208Q70 196 48 202Q69 188 74 153L58 162Z',4)+
    p('#479bfb','M75 168Q70 191 58 198L87 192 97 153Z')+
    p(silk,'M100 134L150 142 164 207 133 212 92 204Z',2)+
    p(gold,'M104 132L142 159 143 207 135 213 131 162Z',2)+
    l('M59 196L94 191 M150 198L162 195 M96 199L128 203',3,honey)+
    p(ebony,'M94 165Q135 175 161 165L164 178Q129 191 89 177Z',2)+
    diamond(135,176,10,star)+tassel(119,179,19,lake)+
    clouds(81,183,.45,honey))
  const staff=rot(68,156,q.staff,
    at(68,157,mageStaff)+glove(67,156,sun))
  const pearl=at(203,121,
    (ult?starWheel(0,0,32,q.angle,star,6):'')+
    o(star,0,0,17,17,2)+p(white,'M-3-10L2-4 11-3 4 3 4 11-3 6-10 9-7 1-12-5-5-4Z')+
    glint(7,-12,8)+glint(19,7,4)+glint(-17,-18,4),energy)
  const casting=rot(151,149,arm*.5,
    glove(185,146,sun)+cuff(173,145,-12,star)+pearl)
  const sleeve=rot(92,147,raise,p(lake,'M107 139Q83 119 63 144L68 173Q94 178 111 156Z',3)+cuff(80,155,-4,star))
  const orrery=ult?at(130,123,starWheel(0,0,99,q.angle*1.7,star,6)+
    seq(3,i=>rot(0,0,i*120+q.angle*1.7,l('M-16-98Q-69-91-82-50',4,'#49f4ff')+glint(-17,-99,11)))):''
  return orrery+boots(step,ebony,star)+at(0,bob,rot(124,179,tilt,
    robe+p(lake,'M137 139 Q155 125 177 135L184 155Q169 174 147 162Z',3)+sleeve+rot(138,129,q.nod,mageHead(q))+casting+staff))
}

// 暗影猎手 · 岚火。Split kingfisher feathers, ritual paint and a living jade totem.
function flameHead(q){
  const feather=at(129,66,
    p(garnet,'M-52 16Q-53-3-76-22Q-50-23-37-13Q-53-32-52-44Q-27-27-19-29L-33-53 Q-6-52 10-31Q20-44 22-57Q39-40 35-23L52-39Q54-16 44-8L64-20Q59-1 43 16Z',4)+
    p('#ffab38','M-42 3Q-51-13-64-18Q-45-16-27-4L-45-34Q-25-20-7-21L-22-46Q-7-37 3-18L22-47Q31-23 18-8L47-29Q44-10 32 2Q2-7-42 3Z')+
    p('#ffdb63','M-18-40Q2-35 8-19L0-20Z M-31-21L-13-11-9-16Z M27-19L24-33 19-18Z')+
    l('M-31 9Q6-1 38 9 M-16 4L-24-3 M11 3L15-3 M-4 2L-10-8',2,plum))
  const fins=pair(
    p(mint,'M92 89Q66 89 49 72 Q51 98 83 116L100 109Z',3)+
    p('#155469','M86 95Q65 89 56 83L82 109Z')+
    o(gold,75,107,6,7,2)+tassel(76,110,14,garnet),130)
  const mask=p(bronze,'M79 75Q82 58 117 59Q151 55 178 75L177 105 Q167 133 144 142L113 139Q84 126 79 75Z',4)+
    p('#ffbc62','M89 83L131 77 168 83 158 98 143 94 130 120 116 100Z')+
    p('#bc3333','M86 90L119 98 94 105 105 114 94 111 103 123 Q89 115 86 90Z M171 89L153 98 169 104 160 109 168 110Z')+
    p('#fff6c0','M89 97L103 104 91 103Z M95 109L112 118 101 116Z M170 100L162 107 171 104Z')+
    p('#aa462c','M137 102L141 109 135 111 128 106Z')+
    l('M112 116Q130 126 161 114 Q150 134 131 130L115 125Z',2,plum)+
    p(white,'M117 124Q109 119 108 109L123 124Z M150 125L167 109Q166 121 157 126Z',2)+
    p(ink,'M117 118L154 118Q140 137 117 118Z')+
    l('M126 121L144 120',3,honey)
  const eyes=at(136,94,
    pair(p(ink,'M-39-12L-4 0 Q-6 16-24 11Q-30 10-33 3Z')+
      (q.focus?p('#afff55','M-32-4L-9 2-24 2Z'):
      p('#fffa66','M-32-6L-8 1Q-16 16-28 4Z')+
      o(ink,-16,3,2.5,5)+o(white,-21,1,2)))+
    pair(p(ink,'M-4-2Q-29-17-44-15L-34-6-5 2Z')+
      l('M-34-14L-18-9',1.5,honey)))
  return fins+mask+rot(132,73,q.hair*.56,feather)+
    p(mint,'M78 64Q118 49 180 65L177 82Q138 71 79 81Z',3)+
    l('M82 67Q129 56 176 68 M82 78Q130 68 174 79',2,gold)+
    diamond(136,69,12,ruby)+pair(gem(107,68,3,amethyst),135)+eyes
}

const jadeFang=p(ebony,'M-41-2L-29-7 32-6 32 5-27 6Z',3)+
  seq(4,i=>l('M'+(-27+i*11)+'-5l6 9',2,honey))+
  p(gold,'M18-5L27-17 43-12 51-4 43 7 24 21 27 10Z',3)+
  p(jade,'M36-11Q57-20 84-8L102-1 88 9Q65 22 35 9L48 3Z',4)+
  p('#158a53','M49 4L95-1 76 10 52 12Z')+
  p('#faffbb','M52-8Q61-13 83-6L97-1 71-4 52 2Z')+
  l('M49 4L93 0',1.5,honey)+diamond(35,0,10,amethyst)+glint(79,-6,8)
const cobra=at(0,0,
  l('M-3 16C34-21-33-8-8-39',12,ink)+l('M-3 16C34-21-33-8-8-39',7,'#84ff6e')+
  p(jade,'M-7-22Q-39-35-16-56L-7-63 9-56Q25-36-7-22Z',3)+
  p(ink,'M-23-49L-10-43Q-17-36-23-49Z M5-49L-6-43Q0-36 5-49Z')+
  diamond(-8,-53,5,ruby)+l('M-8-31L-6-24-2-22 M-6-24L-9-21',1.6,garnet))
function hunter(q){
  const {step,bob,tilt,arm,nod,energy,hair,ult,angle}=q
  const scarf=rot(97,153,hair,
    p(violet,'M118 130Q50 111 30 152L49 144Q43 153 24 153Q30 169 50 165L18 195Q42 202 69 180L50 202Q96 189 118 157Z',4)+
    p('#d080fc','M81 130Q61 132 42 144L71 141 37 158Q67 157 97 138Z')+
    l('M28 192Q65 186 89 145 M48 157Q66 153 71 148',2,honey)+
    clouds(65,165,.47,white))
  const body=p(violet,'M96 127L155 124 160 158 184 200 148 191 141 212 90 206 94 188 71 193Z',4)+
    p(mint,'M95 135L152 138 158 166 94 172Z',2)+
    p(gilt,'M96 143L116 171 132 167 103 135Z M167 188L142 200 124 193 117 180 108 194 92 187 108 175 161 171Z',2)+
    p('#be83fd','M100 186L117 193 135 181 125 207 100 201Z')+
    l('M90 183L106 184 M130 202L170 182',2,honey)+
    seq(6,i=>gem(99+i*10,168+Math.sin(i*.6)*5,3,i%2?jade:amethyst))+
    diamond(134,170,11,jade)+tassel(149,175,-20,garnet)
  const right=rot(151,142,ult?arm*.36:arm*.88,
    p(mint,'M138 130Q157 119 166 129L176 138 192 125 205 146 Q177 174 146 156Z',3)+
    cuff(186,144,-30,amethyst)+glove(201,134,mint)+
    (ult?at(209,121,cobra,energy,(angle-20)*.72+7):
      at(204,123,o(amethyst,0,0,10,10,2)+glint(0,0,8),energy)))
  const left=rot(95,136,arm*.48,
    p(mint,'M87 123Q70 130 81 150L107 172 117 151Z',3)+
    p(violet,'M75 118Q93 114 105 133L76 143 60 125Z',3)+
    l('M65 126L74 136 98 129',3,gold)+gem(82,126,6,jade)+cuff(99,154,47,ruby))
  const swing=at(116+arm*.37,166+arm*.43,jadeFang+glove(0,0,mint),1,-23+arm*.94)
  const seal=ult?at(130,122,seq(3,i=>rot(0,0,i*120-angle*1.7,
    p(jade,'M-92-18Q-90-92 4-95L20-111 35-94Q-42-90-92-18Z',2)+diamond(24,-98,10,amethyst)))):''
  return seal+boots(step,violet,jade)+at(0,bob,rot(120,179,tilt,scarf+body+
    rot(129,131,nod,flameHead(q))+right+left+swing))
}

// 剑圣 · 锦风。Swallowtail standard, lamellar armour, knotted cord and moon blade.
function blade() {
  const pennon=rot(75,146,-2,
    p(gilt,'M69 37L74 9 80 37 78 189 70 190Z',3)+
    p(garnet,'M71 33Q47 46 19 34L18 119 39 98 53 116 71 106Z',4)+
    l('M68 37Q43 48 24 41L23 107 38 91 55 107 65 100',2,honey)+
    at(44,65,seq(6,i=>rot(0,0,i*60,p(gold,'M0-19L4-8-4-8Z')))+gem(0,0,7,ruby))+
    clouds(44,87,.57,white)+gem(74,31,5,ruby))
  const pony=p(ebony,'M121 54Q90-8 43 23 Q52 26 58 34L28 33Q66 46 42 66L59 61Q57 78 44 83 Q75 90 90 49 L103 65Z',4)+
    p('#807497','M110 47Q88 21 57 24Q85 13 110 47Z M75 42Q77 58 56 74Q71 55 63 45Z')+
    p(garnet,'M89 48L105 32Q118 38 120 51L103 63Z',3)+
    l('M99 45L105 39',3,honey)
  const ears=pair(p(olive,'M92 85L62 78Q65 106 92 112Z',3)+p('#5c6026','M85 94L70 85 82 100Z')+gem(79,107,4,ruby),131)
  const face=ears+
    p(olive,'M81 70Q102 30 158 55Q187 61 181 99L171 124Q141 146 105 130L82 110Z',4)+
    p('#c1e04e','M99 87Q147 80 171 91L161 105 137 107 113 99Z')+
    p(ebony,'M78 110Q64 77 89 52Q113 27 161 46 L156 40Q195 56 182 97L161 69 166 82Q148 78 136 60Q126 75 109 77 L114 66Q94 84 93 108L84 97Z',3.5)+
    p('#716a84','M82 70Q104 33 149 47L129 49 100 67 106 58Z M152 51Q173 63 170 71L160 60Z')+
    l('M83 76Q126 42 178 71',9,plum)+l('M83 76Q126 42 178 71',5,garnet)+
    diamond(135,60,10,ruby)+
    at(139,88,
      pair(p(white,'M-8 2L-31-5Q-28 19-11 11Z',2.4)+o(ruby,-16,5,5.5,6,1.5)+o(ink,-14,6,2,3)+o('#fff',-18,4,1.6)+
        p(ink,'M-36-14Q-25-13-4-1L-7 5-31-3Z')+l('M-30-9L-24-6',1,'#986075')))+
    p('#758634','M132 104L137 101 147 105 141 110Z')+
    p('#ae292d','M96 92L111 105 97 100Z M98 105L114 112 104 112Z M161 106L176 98 172 108Z')+
    p(ink,'M109 117Q135 110 166 116Q145 131 109 117Z')+
    p(white,'M119 122Q112 120 112 106L125 119Z M154 121L165 105Q166 121 160 123Z',2)+
    p(ebony,'M116 126Q140 133 158 125L150 139 153 144 131 141Z',2)
  const robes=p(garnet,'M91 125Q116 119 151 125L177 188 188 211 155 201 144 213 95 210 68 195Z',4)+
    p(ebony,'M97 129L142 138 157 174 105 177Z',3)+
    l('M108 143L140 167 160 155 M105 154L133 173 M87 184L81 197 99 202 116 183 153 201',3,honey)+
    p(gold,'M93 162Q117 172 160 163L165 177Q126 188 90 177Z',2.5)+
    gem(128,176,10,ruby)+tassel(131,185,-15,garnet)+
    clouds(110,196,.55,honey)
  const shoulder=at(87,139,
    p(gold,'M-28 9Q-20-33 18-14L29 7 1 21Z',3)+
    p(garnet,'M-20 4Q-14-14 13-10L22 3 1 13Z',2)+
    l('M-24-7Q-32-11-34-19 M-13-16L-15-24',4,plum)+
    p(gold,'M-24-2L-35-23-17-11Z M-16-9L-16-28-4-14Z',2)+
    diamond(1,1,9,ruby)+o(white,-13,3,2)+o(white,14,1,2))
  const fists=p(olive,'M71 148Q64 171 90 175L127 171 109 152Z',3)+
    cuff(101,163,-12,ruby)+glove(115,164,olive)+
    p(olive,'M153 154Q177 155 176 176L147 176Z',3)+glove(151,172,olive)
  const sabre=at(132,172,
    p(ebony,'M-41-5L23-7 26 5-41 6Z',3)+
    seq(4,i=>l('M'+(-34+i*12)+'-5l7 9',2,honey))+
    gem(-40,0,5,ruby)+
    p(silver,'M28-7Q70-6 125-22L113-3Q64 10 27 9Z',3)+
    p('#fff','M35-4Q83-6 121-19L112-11Q82-5 36 1Z')+
    p('#728cc0','M35 2L111-10 69 1Z')+
    p(gold,'M15-21L34-17 31-9 39-6 36 8 28 11 28 16 8 22 17 2Z',2.5)+
    diamond(26,0,10,ruby)+glint(105,-13,13)+glint(85,-2,5),1,-31)
  return pennon+pony+boots(0,garnet,ruby)+robes+face+shoulder+fists+sabre+glove(125,174,olive)
}

// idle (0,1), run (2,3), attack (4,5), ultimate (6,7,8).
const poses=[
 // bob tilt  stride  arm staff raise nod hair energy focus ult angle
  [ 0,  0,    0,   0,-10,  0,  0,   0, 1,   false,false,  0],
  [-4, -1,    0,  -6, -7, -6, -2,   6, 1.1, false,false,  0],
  [-3,  7,   14,   7,-16,  4,  2,  12, .8,  false,false,  0],
  [ 1,  4,  -14, -14, 1, -10, -1,  18, .87, false,false,  0],
  [-1,  8,    3,  22,-13,  5,  4,  14, 1.45,true, false,  0],
  [ 2, -5,    4,  -7,  3, -9, -3,   1, .68, false,false,  0],
  [ 5, -3,    4, -26, -7, -8,  5,   2, .86, true, true,   5],
  [-8,  0,    2, -12,-14,  7, -6,  -6, 1.16,false,true,  21],
  [ 1,  4,    5,  18, -6, -8,  3,  10, 1.03,true, true,  39],
].map(([bob,tilt,step,arm,staff,raise,nod,hair,energy,focus,ult,angle])=>
  ({bob,tilt,step,arm,staff,raise,nod,hair,energy,focus,ult,angle}))
const folder=process.argv[2]||mkdtempSync(join(tmpdir(),'brush-'))
mkdirSync(folder,{recursive:true})
function render(name,cells,size,art){
  const file=join(folder,name+'.svg')
  writeFileSync(file,'<svg xmlns="http://www.w3.org/2000/svg" width="'+cells*size+'" height="'+size+'" viewBox="0 0 '+cells*256+' 256" stroke-linejoin="round" stroke-linecap="round"><defs>'+defs.join('')+'</defs>'+art+'</svg>')
  execFileSync('inkscape',[file,'--export-filename='+join(out,name+'.png'),'--export-png-color-mode=RGBA_8'])
}
function book(id,figure,tint,gemstone) {
  render('hero_'+id,1,512,dais(tint,gemstone)+figure(poses[0]))
  if(id!=='blademaster')render(id+'_anim',9,192,poses.map((q,i)=>at(i*256+7,12,figure(q),.94)).join(''))
}
try {
  book('blademaster',blade,garnet,ruby)
  book('archmage',mage,lake,star)
  book('shadow_hunter',hunter,violet,jade)
} finally {
  if(!process.argv[2])rmSync(folder,{recursive:true,force:true})
}
