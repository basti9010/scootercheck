
(()=>{
 const scene=document.querySelector('.diagnostic-scene');
 const paths=[...scene.querySelectorAll('.data-lanes path')];
 const digits=[...scene.querySelectorAll('.bits text')];
 const bars=[...scene.querySelectorAll('.progress-read')];
 const lengths=paths.map(path=>path.getTotalLength());
 const reduced=matchMedia('(prefers-reduced-motion: reduce)');
 const clamp=x=>Math.max(0,Math.min(x,1));
 const smooth=x=>x*x*(3-2*x);
 let frame,visible=true;
 const element=id=>document.getElementById(id);
 const examples={
   custom:{model:'Ninebot MAX G30',limit:'22 km/h',battery:'71 %',firmware:'Bekannte Custom-Kennung (simuliert)',speed:'22 km/h',note:'Der simulierte Controller meldet eine bekannte Kennung für veränderte Firmware. Die gemeldeten 22 km/h allein erlauben keine Aussage über die installierte Software oder die erreichbare Höchstgeschwindigkeit.'},
   city:{model:'Ninebot MAX G2',limit:'20 km/h',battery:'78 %',firmware:'Im Beispielkatalog',note:'Das konfigurierte Limit entspricht dem Vergleichswert von 20 km/h. Die hier gezeigten Daten liefern keinen Hinweis auf eine Abweichung.'},
   tour:{model:'Ninebot F3 Pro',limit:'35 km/h',battery:'62 %',firmware:'Im Beispielkatalog',note:'Das konfigurierte Limit liegt über dem Vergleichswert von 20 km/h. Dieser Befund allein belegt weder einen Regionswechsel noch eine tatsächlich gefahrene Geschwindigkeit.'}
 };
 let activeScreen='home',activeTab='prüfen',aux='',shelf=false,connected=false;
const records=[
 ['DEMO-TOUR-02','Ninebot F3 Pro','05.12.2026, 14:25','DEMO-F3-018','486 km','35 km/h','62 %','46,8 V','Das konfigurierte Limit überschreitet den Vergleichswert. Die Ursache bleibt offen.',false],
 ['DEMO-CITY-02','Ninebot MAX G2','04.12.2026, 09:12','DEMO-G2-042','721 km','20 km/h','78 %','39,1 V','Im Beispiel stimmen Limit und Vergleichswert überein.',false],
 ['DEMO-PRO-01','Xiaomi Pro 2','03.12.2026, 11:38','DEMO-P2-007','315 km','20 km/h','Nicht ausgelesen','Nicht ausgelesen','Die simulierte Verbindung wurde unterbrochen. Der Batteriezustand bleibt offen.',false],
 ['DEMO-CITY-01','Ninebot MAX G2','28.11.2026, 10:03','DEMO-G2-042','690 km','20 km/h','54 %','37,0 V','Frühere Vergleichsprüfung mit unauffälligem Limit.',true],
 ['DEMO-TOUR-01','Ninebot F3 Pro','27.11.2026, 16:40','DEMO-F3-018','458 km','20 km/h','84 %','50,0 V','Bei dieser früheren Beispielprüfung lag das Limit bei 20 km/h.',true]
].map(([id,model,date,serial,km,limit,battery,voltage,note,archived])=>({id,model,date,note,archived,rows:[['Fahrzeugprofil',model],['Seriennummer',serial],['Kilometerstand',km],['Konfiguriertes Limit',limit],['Vergleichswert','20 km/h'],['Akkustand',battery],['Batteriespannung',voltage]]}));

 records.unshift({id:'DEMO-CFW-22',model:examples.custom.model,date:'06.12.2026, 11:15',note:examples.custom.note,rows:[['Fahrzeugprofil',examples.custom.model],['Seriennummer','DEMO-G30-015'],['Gemeldete Geschwindigkeit',examples.custom.speed],['Konfiguriertes Limit',examples.custom.limit],['Firmware-Abgleich',examples.custom.firmware],['Akkustand',examples.custom.battery]]});

 const caseStudies=[{"key": "maxlimit", "id": "DEMO-MAX-35-25", "model": "Ninebot F3 Pro", "limit": "25 km/h", "battery": "76 %", "rows": [["MaxLimit", "35 km/h"], ["Limit im aktiven Fahrmodus", "25 km/h"]], "note": "Im Steuergerät ist ein MaxLimit von 35 km/h hinterlegt. Für den aktiven Fahrmodus sind 25 km/h eingestellt. Beide Angaben sind Konfigurationswerte. Ob der Scooter 35 km/h erreichen kann oder so schnell gefahren wurde, bleibt mit dieser Auslesung offen."},{"key": "session", "id": "DEMO-SESSION-03", "model": "Ninebot F2 Pro", "kind": "Temporäre Freischaltung", "title": "Nach dem Neustart wieder 20", "teaser": "Drei Auslesungen desselben Scooters zeigen 20, dann 30 und schließlich wieder 20 km/h als eingestelltes Limit.", "note": "Im Vergleichstest steigt das ausgelesene Limit auf 30 km/h. Nach dem Neustart ist der Ausgangswert wieder da. Das spricht im simulierten Fall für eine vorübergehende Freischaltung. Die Daten lassen offen, wie sie ausgelöst wurde.", "rows": [["Zu Beginn · konfiguriertes Limit", "20 km/h"], ["Zweite Auslesung · Limit", "30 km/h"], ["Nach Neustart · Limit", "20 km/h"], ["Firmware-Kennungen", "Bei allen drei Auslesungen gleich"]], "limit": "20 km/h", "battery": "69 %"}, {"key": "persist", "id": "DEMO-PERSIST-04", "model": "Ninebot MAX G2", "kind": "Dauerhaft verändertes Limit", "title": "Die Einstellung bleibt erhalten", "teaser": "Auch nach einem vollständigen Neustart meldet der Controller ein Limit von 32 km/h. Die Firmware-Kennung ist im Serienkatalog bekannt.", "note": "Das Limit von 32 km/h bleibt nach dem Neustart erhalten und weicht vom gewählten Vergleichsprofil ab. Der Befund spricht für eine dauerhaft geänderte Einstellung. Ob sie durch ein anderes Marktprofil oder einen anderen Eingriff entstand, bleibt offen.", "rows": [["Vergleichsprofil · Limit", "20 km/h"], ["Vor Neustart · Limit", "32 km/h"], ["Nach Neustart · Limit", "32 km/h"], ["Aktive Marktregion", "Nicht verifiziert"]], "limit": "32 km/h", "battery": "83 %"}, {"key": "hardware", "id": "DEMO-BOARD-05", "model": "Xiaomi Pro 2", "kind": "Abweichende Hardware", "title": "Ein Controller mit anderer Identität", "teaser": "Ein früherer Bericht gehört zum selben Demo-Fahrzeug. Dashboard und Akku passen noch dazu, die Controller-Kennung hat sich geändert.", "note": "Im fiktiven Vorbericht und in der aktuellen Auslesung stimmen die Kennungen von Dashboard und Akku überein. Die Controller-Kennung unterscheidet sich. Das ist ein Hinweis auf einen Austausch. Auch eine Reparatur erklärt den Befund. Ob Tuning vorliegt, bleibt offen.", "rows": [["Controller · frühere Prüfung", "DEMO-CTRL-A"], ["Controller · aktuelle Prüfung", "DEMO-CTRL-B"], ["Dashboard und Akku", "Kennungen unverändert"], ["Konfiguriertes Limit", "20 km/h"]], "limit": "20 km/h", "battery": "58 %"}];
 for(const c of caseStudies){
   const firmware=c.key==='persist'?'Serienkennung im Beispielkatalog':c.key==='session'?'Kennung in allen Auslesungen gleich':'Kein eindeutiger Softwarebefund';
   examples[c.key]={model:c.model,limit:c.limit,battery:c.battery,firmware,note:c.note,details:c.rows};
   records.push({id:c.id,model:c.model,date:'06.12.2026, 14:30',note:c.note,rows:[['Fahrzeugprofil',c.model],['Firmware-Abgleich',firmware],...c.rows,['Akkustand',c.battery]]});
 }

 let mode='ready',start=0,searching=false,selected=null,record=null;
 const titles={home:'E-Scooter auslesen',confirm:'Profil bestätigen',reading:'E-Scooter auslesen',done:'E-Scooter auslesen',subject:'Zuordnung',report:'Prüfbericht',pdf:'PDF-Prüfbericht'};
 function screen(name){
   activeScreen=name;activeTab='prüfen';aux='';element('secondary-pane').hidden=true;element('knowledge').hidden=true;
   document.querySelectorAll('[data-screen]').forEach(p=>p.hidden=p.dataset.screen!==name);
   element('screen-title').textContent=titles[name];
   // While scanning, keep art collapsed so the Geräte list stays on-screen (iPhone Air).
   element('art').hidden=searching||!['home','reading','done'].includes(name);
   syncChrome();element('app-screen').scrollTop=0;element('app-screen').focus({preventScroll:true});
 }

 const sampleKeys={maxlimit:'DEMO-MAX-35-25',custom:'DEMO-CFW-22',city:'DEMO-CITY-02',tour:'DEMO-TOUR-02',session:'DEMO-SESSION-03',persist:'DEMO-PERSIST-04',hardware:'DEMO-BOARD-05'};
 // Live query — never cache a stale NodeList; never use Element.animate / WAAPI here.
 function scannerButtons(){return [...document.querySelectorAll('#devices [data-car]')]}
 const DISCOVER_GAP_MS=reduced.matches?0:220;
 let discoveryTimer=0,found=0,allSignals=false,discoverToken=0;
 function resetDeviceReveal(btn){
   if(!btn)return;
   btn.classList.remove('is-revealing');
   btn.style.opacity='';
   btn.style.transform='';
   btn.style.pointerEvents='';
   btn.style.filter='';
 }
 function updateDiscoveryStatus(){
   const status=element('discovery-status');
   if(!status)return;
   if(!searching)status.textContent='';
   else if(found)status.textContent=found+' gefunden · sucht · Signal live';
   else status.textContent='sucht · Signal live';
 }
 function scanList(){
   const buttons=scannerButtons();
   buttons.forEach((b,index)=>{
     const show=searching&&index<found;
     if(!show){resetDeviceReveal(b);b.hidden=true;return}
     resetDeviceReveal(b);
     b.hidden=false;
   });
   const extra=element('ble-extra');
   if(extra)extra.hidden=!(allSignals&&searching&&found===buttons.length);
   updateDiscoveryStatus();
 }
 function stopDiscoverTimer(){
   if(discoveryTimer){clearTimeout(discoveryTimer);discoveryTimer=0}
 }
 function discover(){
   // Pure setTimeout chain — no async/await, no WAAPI, no anim.finished (iOS hang).
   stopDiscoverTimer();
   const token=++discoverToken;
   const buttons=scannerButtons();
   found=0;
   buttons.forEach(b=>{resetDeviceReveal(b);b.hidden=true});
   updateDiscoveryStatus();
   if(!searching){scanList();return}
   if(!buttons.length){
     element('discovery-status').textContent='Keine Demo-Geräte im DOM.';
     return;
   }
   element('devices').hidden=false;
   // Match app: device list is the focus — collapse the tall art so results aren't below the fold.
   element('art').hidden=true;
   element('app-screen').scrollTop=0;
   let i=0;
   const tick=()=>{
     discoveryTimer=0;
     if(!searching||token!==discoverToken)return;
     if(i>=buttons.length){
       element('discovery-status').textContent=found+' in der Nähe';
       return;
     }
     const btn=buttons[i];
     resetDeviceReveal(btn);
     btn.hidden=false;
     found=i+1;
     i+=1;
     updateDiscoveryStatus();
     const extra=element('ble-extra');
     if(extra)extra.hidden=!(allSignals&&searching&&found===buttons.length);
     // Keep the newest row in view inside the phone viewport.
     try{btn.scrollIntoView({block:'nearest',inline:'nearest'})}catch(_){}
     discoveryTimer=setTimeout(tick,DISCOVER_GAP_MS);
   };
   // First device on next macrotask — visible immediately after tap.
   discoveryTimer=setTimeout(tick,0);
 }
 function recent(){
   element('recent-demo').hidden=searching;
   if(searching)return;
   const box=element('recent-list');box.replaceChildren();const seen=new Set();
   for(const r of records){
     if(r.archived||seen.has(r.model))continue;
     seen.add(r.model);const b=node('button',r.model);b.className='app-row';b.append(node('small',r.date));b.onclick=()=>showRecord(r);box.append(b);
     if(seen.size===3)break;
   }
 }
 element('all-recent').onclick=()=>openPane('fahrzeuge');
 function readings(list){
   const grid=node('dl','');grid.className='meter-grid';
   for(const [label,value] of list){const cell=node('div','');cell.append(node('dt',label),node('dd',value));grid.append(cell)}
   pane.append(grid);
 }
 function sourceRow(key,label){
   return records.find(r=>r.id===sampleKeys[key])?.rows.find(([name])=>name===label)?.[1];
 }
 function controls(){
   element('primary').textContent=selected?'Fahrzeug verbinden':searching?'Suche stoppen':'Nach E-Scootern suchen';
   element('ble-status').textContent=selected?examples[selected].model+' ausgewählt':searching?'sucht · Signal live':'Bluetooth bereit';
   element('devices').hidden=!searching;
   // App scan UI is the list — don't keep the hero art covering results on small phones.
   if(activeScreen==='home')element('art').hidden=!!searching;
   recent();syncChrome();
   scannerButtons().forEach(b=>b.setAttribute('aria-pressed',String(selected===b.dataset.car)));
 }
 element('primary').onclick=()=>{
   if(selected){element('confirm-model').textContent=examples[selected].model;element('identified').textContent='';screen('confirm');return}
   searching=!searching;
   if(!searching){
     stopDiscoverTimer();
     found=0;discoverToken++;
     scannerButtons().forEach(b=>{resetDeviceReveal(b);b.hidden=true});
     if(activeScreen==='home')element('art').hidden=false;
   }
   controls();
   discover();
 };
 scannerButtons().forEach(b=>b.onclick=()=>{selected=b.dataset.car;controls();element('primary').focus()});
 element('cancel').onclick=()=>screen('home');
 element('identify').onclick=()=>{element('identified').textContent='Demo-Fahrzeug identifiziert. Profil bereit zum Auslesen.'};
 element('read').onclick=()=>{
   if(mode==='reading')return;
   mode='reading';start=performance.now();screen('reading');resume();
   function advance(){
     const pct=Math.min(100,Math.floor((performance.now()-start)/100));element('meter').value=pct;
     const status=pct<15?'Verbindung wird aufgebaut':pct<45?'Steuergeräte auslesen':pct<70?'Fahrzeugdaten auslesen':'Batteriedaten auslesen';
     if(element('phase').textContent!==status)element('phase').textContent=status;
     if(pct<100){if(reduced.matches)resume();setTimeout(advance,125);return}
     mode='done';connected=true;resume();screen('done');openPane('live');
   }
   advance();
 };
 element('evaluate').onclick=()=>screen('subject');
 function finish(skip){
   const car=examples[selected],date=new Date();
   record={model:car.model,id:'DEMO-'+date.getTime().toString(36).toUpperCase(),date:date.toLocaleString('de-DE'),note:car.note,rows:[
     ['Fahrzeugprofil',car.model],['Firmware-Abgleich',car.firmware],['Konfiguriertes Limit',car.limit],['Vergleichswert','20 km/h'],['Akkustand',car.battery]
   ]};
   if(selected==='maxlimit')record.rows=record.rows.filter(([k])=>k!=='Konfiguriertes Limit'&&k!=='Vergleichswert');
   if(car.details)record.rows.push(...car.details.filter(([k])=>!record.rows.some(([key])=>key===k)));
   const serial=sourceRow(selected,'Seriennummer');if(serial)record.rows.push(['Seriennummer',serial]);
   if(car.speed)record.rows.push(['Gemeldete Geschwindigkeit',car.speed]);
   if(!skip){for(const [id,title] of [['plate','Kennzeichen'],['person','Nutzer']]){const v=element(id).value.trim();if(v)record.rows.push([title,v])}}
   records.unshift(record);showRecord(record);
 }
 function showRecord(entry){record=entry; element('report-model').textContent=record.model;element('ref').textContent=record.id+' · '+record.date;
   element('assessment').textContent=record.note;element('findings').replaceChildren();
   for(const [key,value] of record.rows){const row=document.createElement('div'),dt=document.createElement('dt'),dd=document.createElement('dd');dt.textContent=key;dd.textContent=value;row.append(dt,dd);element('findings').append(row)}
   screen('report');
 }
 element('finish').onclick=()=>finish(false);element('skip').onclick=()=>finish(true);
 let currentPdf=null,pdfGeneration=0;
 element('pdf').onclick=async()=>{
   const pdf=new window.jspdf.jsPDF();pdf.setFillColor(18,23,28);pdf.rect(0,0,210,48,'F');
   pdf.setTextColor(107,219,194);pdf.setFontSize(13);pdf.text('ScooterCheck',18,17);
   pdf.setTextColor(250);pdf.setFontSize(21);pdf.text('Musterprüfbericht',18,34);
   pdf.setTextColor(24,36,39);pdf.setFontSize(12);pdf.text(record.id+'  |  '+record.date,18,62);
   let y=79;for(const [k,v] of record.rows){pdf.setFont('helvetica','bold');pdf.text(k,18,y);pdf.setFont('helvetica','normal');const lines=pdf.splitTextToSize(v,105);pdf.text(lines,85,y);y+=Math.max(11,lines.length*6+5)}
   pdf.setFont('helvetica','bold');pdf.text('Technische Bewertung',18,y+10);pdf.setFont('helvetica','normal');pdf.text(pdf.splitTextToSize(record.note,172),18,y+21);
   pdf.setFontSize(10);pdf.text('Interaktive Web-Demo mit simulierten Fahrzeugdaten.',18,278);currentPdf=pdf;
   const generation=++pdfGeneration;
   screen('pdf');
   const canvas=document.createElement('canvas');canvas.id='pdf-sheet';canvas.setAttribute('role','img');canvas.setAttribute('aria-label','PDF-Prüfbericht '+record.id);canvas.hidden=true;
   element('paper-scroll').replaceChildren(canvas);element('paper-scroll').classList.remove('magnified');
   element('pdf-zoom').hidden=true;element('pdf-zoom').setAttribute('aria-pressed','false');element('pdf-zoom').textContent='Seite vergrößern';
   element('pdf-status').textContent='PDF wird geladen …';
   try{
     await window.renderScooterPdf(pdf.output('arraybuffer'),canvas,element('paper-scroll').clientWidth);
     if(generation!==pdfGeneration)return;
     canvas.hidden=false;element('pdf-status').textContent='Seite 1 von 1';element('pdf-zoom').hidden=false;
   }catch(error){if(generation===pdfGeneration)element('pdf-status').textContent='Die Vorschau konnte nicht geladen werden. Der PDF-Download ist verfügbar.'}

 };
 element('pdf-back').onclick=()=>{pdfGeneration++;showRecord(record)};
 element('pdf-download').onclick=()=>{if(currentPdf)currentPdf.save('ScooterCheck-'+record.id+'.pdf')};
 element('pdf-zoom').onclick=()=>{const wide=element('paper-scroll').classList.toggle('magnified');element('pdf-zoom').setAttribute('aria-pressed',String(wide));element('pdf-zoom').textContent=wide?'Ganze Seite anzeigen':'Seite vergrößern'};
 element('again').onclick=()=>{mode='ready';connected=false;searching=false;selected=null;record=null;element('person').value='';element('plate').value='';controls();screen('home');resume()};
 const names={'prüfen':'Prüfen',fahrzeuge:'Fahrzeuge',akten:'Akten',mehr:'Mehr',live:'Live',gerät:'Gerät',daten:'Daten',analyse:'Analyse',details:'Details'};
 const icons={'prüfen':'M12 2 21 6v6c0 5-6 9-9 10-3-1-9-5-9-10V6z M8 12l3 3 5-6',fahrzeuge:'M4 17h10l4-11h-4 M4 17a2 2 0 1 0 .1 0 M19 16a2 2 0 1 0 .1 0 M16 11l3 5',akten:'M3 6h7l2 2h9v12H3z',mehr:'M12 3a9 9 0 1 0 .1 0 M7 12h.2 M12 12h.2 M17 12h.2',live:'M3 17a9 9 0 1 1 18 0 M12 14l5-6',daten:'M3 4h18v16H3z M7 9h1 M10 9h7 M7 14h1 M10 14h7',details:'M12 3a9 9 0 1 0 .1 0 M12 11v6 M12 7v1'};
 icons.gerät=icons.fahrzeuge;icons.analyse=icons['prüfen'];
 function syncChrome(){
   const vehicle=connected&&['live','gerät','daten','analyse','details'].includes(activeTab);
   const bar=element('tabbar');bar.replaceChildren();
   for(const tab of vehicle?['live','gerät','daten','analyse','details']:['prüfen','fahrzeuge','akten','mehr']){
     const b=document.createElement('button');b.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+icons[tab]+'"/></svg>'+names[tab];
     if(tab===activeTab)b.setAttribute('aria-current','page');
     b.onclick=()=>{if(tab==='prüfen')screen(activeScreen);else openPane(tab)};bar.append(b);
   }
   const home=!aux&&activeScreen==='home';
   element('statusline').hidden=!home;element('primary').hidden=!home;
   element('statuscopy').textContent=element('ble-status').textContent;
   element('subtitle').textContent=selected?'Ausgewähltes Fahrzeug verbinden und auslesen.':searching?'sucht · Signal live':'Scooter per Bluetooth suchen und technisch auslesen.';
   if(home)element('screen-title').textContent='';
   element('disconnect').hidden=!connected;
 }
 const pane=element('secondary-pane');
 function node(tag,text){const n=document.createElement(tag);n.textContent=text;return n}
 function row(title,fn,sub){const b=node('button',title);b.className='app-row';if(sub)b.append(node('small',sub));b.onclick=fn;pane.append(b);return b}
 function note(text){pane.append(node('p',text))}
 function openPane(tab,sub=''){
   activeTab=tab;aux=sub||tab;
   document.querySelectorAll('[data-screen]').forEach(p=>p.hidden=true);element('art').hidden=true;
   element('knowledge').hidden=true;pane.hidden=false;pane.replaceChildren();
   element('screen-title').textContent=sub||names[tab];element('app-screen').scrollTop=0;syncChrome();
   if(sub&&tab!=='details'){row('Zurück',()=>openPane(tab))}
   if(tab==='mehr'){
     if(sub==='Wissensbasis'){element('knowledge').hidden=false;return}
     if(sub==='Einstellungen'){
       row('Darstellung',()=>openPane('mehr','Darstellung'));row('Datenschutz',()=>openPane('mehr','Datenschutz'));return
     }
     if(sub==='Darstellung'){const label=node('label','Schriftgröße');const input=document.createElement('input');input.type='range';input.min=90;input.max=120;input.value=element('panels').dataset.scale||100;input.oninput=()=>{element('panels').dataset.scale=input.value;element('panels').style.zoom=input.value+'%'};label.append(input);pane.append(label);return}
     if(sub==='Datenschutz'){note('Die Demo simuliert Bluetooth und speichert Prüfungen nur während dieser Sitzung. PDF-Berichte werden auf deinem Gerät erstellt.');return}
     note('Wissensbasis, Einstellungen und Administration.');row('Wissensbasis',()=>openPane(tab,'Wissensbasis'),'FAQ zur Diagnose und Bewertung');row('Einstellungen',()=>openPane(tab,'Einstellungen'),'Darstellung, Auslesen, Datenschutz, Konto');return
   }
   if(tab==='akten'){
     element('screen-title').textContent=shelf?'Archiv':'Prüfungen';
     const seg=document.createElement('div');seg.className='segments';
     for(const [flag,title] of [[false,'Aktiv'],[true,'Archiv']]){const b=node('button',title+' ('+records.filter(r=>!!r.archived===flag).length+')');b.setAttribute('aria-pressed',String(shelf===flag));b.onclick=()=>{shelf=flag;openPane(tab)};seg.append(b)}pane.append(seg);
     const items=records.filter(r=>!!r.archived===shelf);if(!items.length)note(shelf?'Archiv ist leer':'Noch keine Prüfungen');
     for(const r of items){row(r.model,()=>showRecord(r),r.date);row(shelf?'Wiederherstellen':'Archivieren',()=>{r.archived=!r.archived;openPane(tab)})}
     row('Neue Prüfung',()=>element('again').click());return
   }
   if(tab==='fahrzeuge'){note('Aus gespeicherten Prüfprotokollen — keine separate Datenbank.');if(!records.length)note('Noch keine Fahrzeuge');for(const model of new Set(records.map(r=>r.model))){if(!sub)row(model,()=>openPane(tab,model));else if(model===sub)for(const r of records.filter(r=>r.model===model))row(r.id,()=>showRecord(r),r.date)}return}
   const car=examples[selected];if(!car)return;

   const battery=car.battery, voltage=sourceRow(selected,'Batteriespannung')||'Nicht erfasst';
   if(tab==='live'){
     note(car.model+' · simulierte Telemetrie');
     readings([['Speed',car.speed||'0 km/h'],['Batterie',battery],['Leistung',car.speed?'185 W':'0 W'],['Temp.','24 °C']]);
     row('Analyse',()=>openPane('analyse'),'Technische Befunde ansehen');return
   }
   if(tab==='gerät'){note(car.model);readings([['Fahrzeugkennung',sourceRow(selected,'Seriennummer')||'Nicht erfasst'],['Firmware-Abgleich',car.firmware]]);return}
   if(tab==='daten'){note('Roh-/Messdaten');readings([['Konfiguriertes Limit',car.limit],['Gemeldete Geschwindigkeit',car.speed||'0 km/h'],['Batterie',battery],...(car.details||[]).filter(([k])=>k!=='Konfiguriertes Limit')]);return}
   if(tab==='analyse'){note('Technische Bewertung');pane.append(node('p',car.note));row('Prüfbericht öffnen',()=>screen('subject'),'Zuordnung ergänzen und Protokoll erstellen');return}
   if(tab==='details'){
     const seg=node('div','');seg.className='segments';
     for(const label of ['Batterie','Expert']){
       const b=node('button',label);b.setAttribute('aria-pressed',String((sub||'Batterie')===label));b.onclick=()=>openPane('details',label);seg.append(b)
     }
     pane.append(seg);
     if(sub==='Expert'){readings([['Fahrzeugprofil',car.model],['Firmware-Abgleich',car.firmware],['Limit',car.limit]]);return}
     readings([['Ladezustand',battery],['Spannung',voltage],['Temperatur','24 °C'],['Ladezyklen','Nicht erfasst']]);return
   }
 }
 element('disconnect').onclick=()=>{if(window.confirm('Bluetooth-Verbindung zum Fahrzeug trennen?'))element('again').click()};
 element('searchmodes').onclick=e=>{if(e.target.tagName!=='BUTTON')return;for(const b of element('searchmodes').children)b.setAttribute('aria-pressed',String(b===e.target));allSignals=e.target!==element('searchmodes').firstElementChild;element('filter-note').hidden=!allSignals;scanList()};


 const dialog=element('phone-dialog'),phone=document.querySelector('.device'),normal=element('phone-slot');

 let opener,flight,closing=false;
 function fly(from,to,reverse=false){
   const inView=from.bottom>0&&from.top<innerHeight&&from.right>0&&from.left<innerWidth;
   if(reduced.matches||!inView||!from.width||!to.width){
     return dialog.animate(reverse?[{opacity:1},{opacity:0}]:[{opacity:0},{opacity:1}],{duration:120});
   }
   const scale=from.width/to.width;
   const box=dialog.getBoundingClientRect();
   const x=from.left-box.left-(to.left-box.left)*scale;
   const y=from.top-box.top-(to.top-box.top)*scale;
   const small={transform:'translate('+x+'px,'+y+'px) scale('+scale+')',transformOrigin:'0 0'};
   const full={transform:'none',transformOrigin:'0 0'};
   return dialog.animate(reverse?[full,small]:[small,full],{duration:reverse?270:470,easing:reverse?'cubic-bezier(.4,0,.7,1)':'cubic-bezier(.16,1,.3,1)'});
 }
 function enlarge(button){
   if(dialog.open)return;
   // Same beat as scroll story: center + grow into a readable phone, shrink back on close.
   if(matchMedia('(min-width:900px)').matches&&typeof window.__scScrollPhoneFocus==='function'){
     window.__scScrollPhoneFocus();
   }
   const open=()=>{
     opener=button;const before=phone.getBoundingClientRect();normal.style.minHeight=Math.max(before.height,1)+'px';
     element('large-slot').append(phone);dialog.showModal();element('leave-zoom').focus({preventScroll:true});
     const target=phone.getBoundingClientRect();flight=fly(before,target);
   };
   // Let the scroll focus settle on large screens so the fly starts from the grown phone.
   if(matchMedia('(min-width:900px)').matches){setTimeout(open,reduced.matches?0:380)}else open();
 }
 function restore(){
   if(flight)flight.cancel();closing=false;normal.append(phone);normal.style.minHeight='';
   if(opener)opener.focus({preventScroll:true});
 }
 function dismiss(){
   if(!dialog.open||closing)return;
   closing=true;if(flight)flight.cancel();
   const near=normal.getBoundingClientRect(),large=phone.getBoundingClientRect();
   const h=parseFloat(normal.style.minHeight),w=h*390/844;
   const target={width:w,top:near.top,bottom:near.top+h,left:near.left+(near.width-w)/2,right:near.right};
   flight=fly(target,large,true);flight.finished.then(()=>{if(dialog.open)dialog.close()},()=>{if(dialog.open)dialog.close()});
 }
 element('enlarge').onclick=element('nav-demo').onclick=e=>enlarge(e.currentTarget);
 element('leave-zoom').onclick=dismiss;
 dialog.addEventListener('cancel',e=>{e.preventDefault();dismiss()});
 dialog.addEventListener('close',restore);
 dialog.addEventListener('click',e=>{if(e.target!==dialog)return;const r=dialog.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)dismiss()});
 const observer=new MutationObserver(()=>{
   const on=activeScreen==='reading'&&!aux;phone.classList.toggle('is-reading',on);
 });
 observer.observe(element('panels'),{attributes:true,subtree:true,attributeFilter:['hidden']});
 document.querySelectorAll('[data-sample]').forEach(b=>b.onclick=()=>{
   if(mode==='reading'){enlarge(b);return}
   const chosen=records.find(r=>r.id===b.dataset.sample);
   if(chosen){showRecord(chosen);enlarge(b)}
 });

 controls();
 function draw(now){
   const t=mode==='ready'?0:mode==='done'?20:Math.min(20,(now-start)/500);
   digits.forEach((digit,index)=>{
     const lane=Math.floor(index/5);
     const phase=((reduced.matches?10:t)/5.6+(index%5)/5+lane*.10)%1;
     const point=paths[lane].getPointAtLength(phase*lengths[lane]);
     const fade=smooth(clamp(phase/.11))*smooth(clamp((1-phase)/.13));
     digit.setAttribute('opacity',fade*smooth(clamp(t))*smooth(clamp(18-t)));
     digit.setAttribute('transform','translate('+point.x+' '+point.y+')');
   });
   [[3,9],[7,14],[12,18]].forEach(([a,b],i)=>bars[i].setAttribute('width',145*smooth(clamp((t-a)/(b-a)))));
   if(mode==='reading'&&visible&&!document.hidden&&!reduced.matches)frame=requestAnimationFrame(draw);
 }
 function resume(){cancelAnimationFrame(frame);draw(performance.now())}
 new IntersectionObserver(([entry])=>{visible=entry.isIntersecting;resume()}).observe(scene);
 document.addEventListener('visibilitychange',resume);
 reduced.addEventListener('change',resume);
 resume();
})();
