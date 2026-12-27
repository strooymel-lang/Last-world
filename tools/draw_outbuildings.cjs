// Run with node and sharp from the project root. Coordinates in game pixels.
const sharp = require("sharp")
const ink="#301d21", oak="#76432b", gold="#d4924e", cream="#ffdfa1"
let svg, tier, seed
const rnd=()=> (seed=seed*16807%2147483647)/2147483647
function start(w,h){
 seed=97
 svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${w*4}" height="${h*4}" viewBox="0 0 ${w} ${h}" stroke-linejoin="round" stroke-linecap="round"><defs>`
 for(let [id,a,b] of [["glass","#bfefde","#266074"],["wall","#5e3c32","#ffc778"],["door","#412131","#a76634"],["fur","#fff0cd","#b79873"]]){
 svg+=`<linearGradient id="${id}" x2="0" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`
 }
 svg+='</defs>'
}
function path(d,c,stroke=ink,width=1){
 svg+=`<path d="M${d}" fill="${c}" stroke="${stroke}" stroke-width="${width}"/>`
}
const line=(d,c,w)=>path(d,"none",c,w)
const box=(x,y,w,h,c,s=ink,t=1)=>path(`${x} ${y}h${w}v${h}h-${w}Z`,c,s,t)
const dot=(x,y,r,c)=>{svg+=`<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`}
function beam(d,w=3){
 line(d,ink,w+1.3);line(d,oak,w); line(d,gold,w*.35)
}
async function bake(name,w){
 await sharp(Buffer.from(svg+"</svg>")).resize(w*(tier+1)).png().toFile('assets/'+name+'_'+tier+'.png')
}
function house(g){
 start(96,64)
 path("6 55L27 41H91L95 52L77 63H12Z","#221b2280","none")
 path("6 35L75 32L89 20V49L75 60H6Z","#553834")
 box(6,30,69,29,g?"#234344":"url(#wall)")
 for(let j=0;j<2;j++)for(let i=6;i<75;i+=9){
 let x=i+(j?3:0)
 box(x,52+j*3.6,Math.min(9,75-x),3.6,["#857468","#695e5a","#988879"][Math.floor(rnd()*3)],ink,.6)
 if(tier)line(x+" "+(52.5+j*3.6)+"h5","#c0ad8c",.55)
 }
 for(let x of [8,24,56,72]){
 beam(x+" 31v21")
 if(tier)line(x+" 40l"+(x<40?6:-6)+" -6",oak,2)
 }
 for(let x of [11,59]){
 box(x,36,10,14,"#382931")
 box(x+1,37,8,11,g?"url(#glass)":"#ffb541",oak)
 line((x+5)+" 37v12m-4 -7h8",ink,1.3)
 beam((x-1)+" 50h12",2)
 if(tier)line((x+2)+" 38h2v2",cream,1)
 }
 for(let j=0;j<2;j++){
 let x=76+j*6
 path(x+" "+(34-j*5)+"l5 -4v16l-5 4Z",g?"url(#glass)":"#b57436")
 }
 beam("75 54l13 -10",2)
 if(!g){
 box(61,4,8,18,"#71625b");box(60,2,10,4,"#9b8b76")
 if(tier)line("62 7h4m-1 1v2","#cbb692",1)
 }
 path("1 33L17 7H80L95 24L77 34Z","#412c2b")
 for(let row=0;row<5;row++){
 let a=17-row*3,b=80+row*2.6
 for(let x=a;x<78;x+=8){
 let w=Math.min(8,78-x)
 let col=g?"url(#glass)":["#354056","#404862","#54516a","#494356"][Math.floor(rnd()*4)]
 let y=7+row*5
 path(x+" "+y+"h"+w+"l-3 5h-"+w+"Z",col,g?"#22515a":ink,.65)
 if(tier)line((x+.2)+" "+(y+.7)+"h"+(w-.5),g?"#edfff1":"#998697",.55)
 if(tier==2)line((x+2)+" "+(y+1)+"l-1.7 3",g?"#d1f5d9":"#73657b",.65)
 }
 path("78 "+(7+row*5)+"L"+b+" "+(7+row*3.5)+"l3 3.5L75 "+(12+row*5)+"Z",g?"#458587":"#393146",ink,.6)
 }
 beam("2 33L17 7H80L94 24L76 34H2")
 if(g)for(let x=28;x<=76;x+=12)beam(x+" 8l-15 24",1.6)
 path("25 55V31L40 15L55 31V55Z",g?"url(#glass)":"url(#wall)")
 for(let x of [26,54])beam(x+" 31v23")
 path("31 56V42Q40 32 49 42V56Z","url(#door)",ink,2)
 for(let x=34;x<49;x+=3)line(x+" 42v13",oak,.8)
 line("40 39v17M32 44h4m8 0h4M32 52h4m8 0h4",ink,1.5)
 dot(42,48,1,gold)
 beam("21 34L40 13L59 34",4)
 beam("25 33h30",2)
 if(g){
 line("40 32v-9","#365f29",1.6)
 path("40 29Q32 29 34 24Q39 24 40 29Q41 22 46 22Q46 28 40 29","#98c94d","#325427")
 }else{
 path("33 25l7 -6 7 6v9l-7 3 -7 -3Z","#ffe8ba",oak)
 path("38 23h4v3h3v4h-3v4h-4v-4h-3v-4h3Z","#ad2530","none")
 }
 for(let j=0;j<2;j++)box(29-2*j,56+3*j,22+4*j,3,j?"#8d7862":"#c1a37b")
 for(let x of [8,57]){
 box(x,53,15,5,oak);beam(x+" 53h15",1.6)
 for(let i=0;i<10+tier*4;i++){
 let a=x+rnd()*14,b=52-rnd()*(g?7:3)
 dot(a,b,1.9,"#34462c");dot(a-.4,b-.6,1.3,i%2?"#75933f":"#aabb4e")
 if(tier&&i%3==0)dot(a,b,.85,g?"#f66033":"#ffe47a")
 }
 }
 if(tier==2)for(let i=0;i<3900;i++)dot(8+rnd()*66,11+rnd()*45,.18+rnd()*.46,i%2?"#ffefaf32":"#31112745")
}
function goat(){
 start(324,28)
 for(let f=0;f<9;f++){
 let t=(f-1)*Math.PI/4,m=f?1:0,b=m*.65*Math.cos(2*t)
 svg+='<g transform="translate('+36*f+' 0)">'
 for(let j of [0,1,2,3]){
 let x=[10,23,8,21][j],p=t+j*Math.PI/2,dx=3*m*Math.sin(p),y=26-2*m*Math.max(0,Math.cos(p))
 let d=x+" 16l"+(dx*.6-1)+" 5L"+(x+dx)+" "+y
 line(d,ink,2.6);line(d,j<2?"#654334":"#ae7549",1.6);line((x+dx)+" "+y+"h1",ink,1.9)
 }
 svg+='<g transform="translate(0 '+b+')">'
 path("8 13Q4 13 3 8L9 10Z","#f7dfb2")
 path("6 17Q4 10 11 10L20 10L25 5L29 10L24 18L19 20L10 20Z","url(#fur)","#65402d",.8)
 path("6 15Q6 10 12 10L14 13L11 12L10 16Z M18 10L23 7L26 11L22 17L21 14L19 16Z","#98623e","none")
 path("27 9Q26 4 20 2Q27 2 29 8Z M29 8Q30 4 25 1Q31 3 31 9Z","#deb47b","#462623",.8)
 path("28 13L29 19L32 14Z","#e6c58c","#744933",.6)
 path("25 10L26 7L30 7L34 12L33 14L29 14L26 12L22 10L21 8Z","#975537","#512e25",.9)
 line("30 8l2 4h1","#f9dfb9",1.6)
 dot(29,10,1.05,ink);dot(29.3,9.7,.35,"#fff");dot(33,12,.7,ink)
 if(tier)for(let j=0;j<24;j++)dot(9+rnd()*13,12+rnd()*6,.41,j%2?"#fff6cf50":"#71492025")
 svg+='</g></g>'
 }
}
;(async()=>{for(tier=0;tier<3;tier++){
 house(false);await bake("b_clinic",96)
 house(true);await bake("b_glasshouse",96)
 goat();await bake("goat",324)
}})()
