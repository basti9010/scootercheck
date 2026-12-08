(()=>{
 const search=document.querySelector('#search');
 const result=document.querySelector('#result');
 if(!search||!result)return; // Landing page has no FAQ search box.
 const fold=s=>s.toLocaleLowerCase('de').replace(/ä/g,'ae').replace(/ö/g,'oe').replace(/ü/g,'ue').replace(/ß/g,'ss');
 search.addEventListener('input',e=>{
   const term=fold(e.target.value.trim());
   let count=0;
   for(const group of document.querySelectorAll('.group')){
     let hits=0;
     for(const q of group.querySelectorAll('.question')){
       q.hidden=!fold(q.textContent).includes(term);
       if(!q.hidden)hits++;
     }
     group.hidden=!hits;
     group.open=!!term&&!!hits;
     count+=hits;
   }
   result.textContent=term?count+' passende Fragen':'';
 });
 function mark(){
   for(const a of document.querySelectorAll('.side a'))a.classList.toggle('active',a.hash===location.hash);
 }
 window.addEventListener('hashchange',mark);
 mark();
})();
