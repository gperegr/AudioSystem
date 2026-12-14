/* Registers the service worker that keeps Audio Lab usable offline after the first visit.
 * Skipped for file:// pages (not allowed) and automated browsers, whose request routing a worker would bypass. */
(function(){
    if(!('serviceWorker' in navigator)||navigator.webdriver||!/^https?:$/.test(location.protocol))return;
    if(location.protocol==='http:'&&!['localhost','127.0.0.1','[::1]'].includes(location.hostname))return; // browsers require a secure context
    window.addEventListener('load',()=>{
        navigator.serviceWorker.register('./service-worker.js').then(()=>navigator.serviceWorker.ready).then(registration=>{
            const urls=[location.href.split('#')[0],...performance.getEntriesByType('resource').map(entry=>entry.name)];
            registration.active?.postMessage({type:'cache-urls',urls});
            // Files fetched later in the first visit (menu backgrounds, rooms, textures) are handed over as well.
            if(typeof PerformanceObserver!=='function')return;
            let pending=[],timer=0;
            new PerformanceObserver(list=>{
                pending.push(...list.getEntries().map(entry=>entry.name));clearTimeout(timer);
                timer=setTimeout(()=>{const batch=pending;pending=[];registration.active?.postMessage({type:'cache-urls',urls:batch});},400);
            }).observe({type:'resource'});
        }).catch(error=>window.AppErrors?.report('Modo offline',error,{silent:true}));
    },{once:true});
})();
