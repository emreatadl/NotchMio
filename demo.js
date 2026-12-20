const $=s=>document.querySelector(s),video=$('video')
$('#watch').onclick=()=>{video.scrollIntoView({block:'center'});video.play().catch(()=>{})}
for(const id of ['home','focus']) $('#'+id).onclick=()=>{
 for(const key of ['home','focus']) $('#'+key).setAttribute('aria-pressed',id===key)
 for(const part of document.querySelectorAll('.panel>div'))part.hidden=(part.id==='timer')!==(id==='focus')
}
let playing=true,track=0
function music(){
 $('#song').textContent=['Daybreak','Blue hour','Tides'][track]
 $('#toggle').textContent=playing?'Ⅱ':'▶'
 $('#toggle').setAttribute('aria-label',playing?'Pause':'Play')
 $('.bar i').style.animationPlayState=playing?'running':'paused'
 $('.music img').style.filter='hue-rotate('+track*65+'deg)'
}
$('#toggle').onclick=()=>{playing=!playing;music()}
for(const id of ['prev','next']) $('#'+id).onclick=()=>{
 track=(track+(id==='next'?1:2))%3;playing=true;music()
 for(const animation of $('.bar i').getAnimations())animation.currentTime=-20000
}
let left=1500,end=0
function tick(){
 if(end)left=Math.max(0,Math.ceil((end-Date.now())/1000))
 if(!left)end=0
 $('#time').textContent=[Math.floor(left/60),left%60].map(x=>String(x).padStart(2,'0')).join(':')
 $('#pause').textContent=end?'Pause':left?'Start':'Reset'
}
for(const b of document.querySelectorAll('[data-min]'))b.onclick=()=>{end=Date.now()+b.dataset.min*60000;tick()}
$('#pause').onclick=()=>{if(!left)left=1500;else end=end?0:Date.now()+left*1000;tick()}
setInterval(tick,300)
