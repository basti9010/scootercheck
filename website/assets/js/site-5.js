
(()=>{
 const time=document.getElementById('phone-time');
 let timer;
 function update(){
   clearTimeout(timer);
   const now=new Date();
   const label=new Intl.DateTimeFormat(undefined,{hour:'2-digit',minute:'2-digit',hourCycle:'h23'}).format(now);
   time.textContent=label;time.dateTime=now.toTimeString().slice(0,5);time.setAttribute('aria-label','Ortszeit '+label);
   if(!document.hidden)timer=setTimeout(update,60000-now.getSeconds()*1000-now.getMilliseconds());
 }
 document.addEventListener('visibilitychange',update);window.addEventListener('pageshow',update);update();
})();
