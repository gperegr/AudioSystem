/* Offline support. Pages load from the network first and fall back to the last copy; scripts,
 * styles, images and audio are served from cache while a fresh copy is fetched in the background.
 * The production build (tools/build-dist.cjs) fills in the version and the hashed files to precache. */
const PRECACHE_VERSION='dev';
const PRECACHE_URLS=[];
const CACHE=`audiolab-${PRECACHE_VERSION}`;

self.addEventListener('install',event=>{
    event.waitUntil(caches.open(CACHE).then(cache=>cache.addAll(PRECACHE_URLS)).then(()=>self.skipWaiting()));
});

self.addEventListener('activate',event=>{
    event.waitUntil(caches.keys()
        .then(keys=>Promise.all(keys.filter(key=>key.startsWith('audiolab-')&&key!==CACHE).map(key=>caches.delete(key))))
        .then(()=>self.clients.claim()));
});

async function remember(request,response){
    if(!response||response.status!==200||response.type!=='basic')return;
    const cache=await caches.open(CACHE),url=new URL(request.url);
    // Development URLs carry ?v=… cache busters: keep only the newest copy of each file.
    if(url.searchParams.has('v'))for(const old of await cache.keys())if(new URL(old.url).pathname===url.pathname&&old.url!==request.url)await cache.delete(old);
    await cache.put(request,response);
}

// The first visit loads before the worker exists; the page then lists what it fetched so it can be cached too.
self.addEventListener('message',event=>{
    if(event.data?.type!=='cache-urls'||!Array.isArray(event.data.urls))return;
    const urls=event.data.urls.filter(href=>{try{return new URL(href).origin===self.location.origin;}catch{return false;}}).slice(0,500);
    event.waitUntil(caches.open(CACHE).then(cache=>Promise.all(urls.map(href=>caches.match(href).then(hit=>hit||fetch(href).then(response=>remember(new Request(href),response)).catch(()=>{})))))
        .then(()=>event.source?.postMessage({type:'cached',count:urls.length})));
});

self.addEventListener('fetch',event=>{
    const {request}=event;
    if(request.method!=='GET'||request.headers.has('range'))return; // audio seeking uses ranges: leave it to the network
    const url=new URL(request.url);
    if(url.origin!==self.location.origin)return; // Spotify, fonts and other services manage their own caching
    if(request.mode==='navigate'){
        event.respondWith(fetch(request).then(response=>{event.waitUntil(remember(new Request('./index.html'),response.clone()));return response;})
            .catch(async()=>(await caches.match(request,{ignoreSearch:true}))||(await caches.match('./index.html'))||Response.error()));
        return;
    }
    event.respondWith(caches.match(request).then(cached=>{
        const network=fetch(request).then(response=>{event.waitUntil(remember(request,response.clone()));return response;});
        if(cached){event.waitUntil(network.catch(()=>{}));return cached;}
        return network;
    }));
});
