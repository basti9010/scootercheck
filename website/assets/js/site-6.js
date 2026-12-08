
(()=>{
 const nav=document.querySelector('.explore-tabs'),tabs=[...nav.children];
 function show(id,scroll){
   const active=tabs.find(b=>b.getAttribute('aria-controls')===id)||tabs[0];
   for(const b of tabs){
     const on=b===active;b.tabIndex=on?0:-1;b.setAttribute('aria-selected',on);
     document.getElementById(b.getAttribute('aria-controls')).hidden=!on;
   }
   if(scroll)nav.scrollIntoView({block:'start'});
 }
 function select(id,scroll){
   if(location.hash!=='#'+id)history.pushState(null,'','#'+id);
   show(id,scroll);
 }
 for(const [i,b] of tabs.entries()){
   b.onclick=()=>select(b.getAttribute('aria-controls'),false);
   b.onkeydown=e=>{
     const indices={ArrowRight:(i+1)%tabs.length,ArrowLeft:(i+tabs.length-1)%tabs.length,Home:0,End:tabs.length-1};
     if(!(e.key in indices))return;e.preventDefault();const next=tabs[indices[e.key]];next.focus();next.click()
   };
 }
 document.querySelectorAll('.webhead nav a').forEach(a=>a.onclick=e=>{if(e.ctrlKey||e.metaKey||e.shiftKey||e.altKey)return;e.preventDefault();select(a.hash.slice(1),true)});
 function restore(){const id=location.hash.slice(1);show(id,tabs.some(b=>b.getAttribute('aria-controls')===id))}
 window.addEventListener('hashchange',restore);restore();
 const input=document.getElementById('model-query'),cards=[...document.querySelectorAll('.model-grid article')];
 if(input){
   function filter(){
     const query=input.value.toLocaleLowerCase('de').trim();let count=0;
     for(const c of cards){c.hidden=!c.querySelector('h3').textContent.toLocaleLowerCase('de').includes(query);if(!c.hidden)count++}
     const mc=document.getElementById('model-count');
     if(mc)mc.textContent=count===0?'Kein passendes Modellprofil gefunden.':count+' von '+cards.length+' Modellfamilien';
   }
   input.addEventListener('input',filter);filter();
 }
})();
