// Phase 2 robustness: project format migration, rejection of newer formats, visible error notices,
// and offline start-up through the service worker.
const {startAppServer}=require('./helpers/static-server.cjs');
const {chromium}=require('playwright');
const assert=require('node:assert/strict');

const project=(version,devices,connections=[])=>({format:'audio-system-project',version,devices,connections,vinyls:[],albums:[],ui:{}});
const device=(id,type,x,y)=>({id,type,x,y,settings:{},powered:true});

(async()=>{
    const app=await startAppServer();
    const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox']});
    try{
        const context=await browser.newContext({viewport:{width:1440,height:1000}}),page=await context.newPage(),errors=[];
        page.on('pageerror',error=>errors.push(error.message));
        require('./helpers/studio-entry.cjs')(page);
        await page.goto(app.url);
        await page.locator('#headphone-calibration-skip').click();
        await page.getByRole('button',{name:'Agora não',exact:true}).click();

        async function importProject(value){
            const outcome=page.evaluate(()=>new Promise(resolve=>window.addEventListener('audio-project-import',event=>resolve(event.detail.ok),{once:true})));
            await page.locator('#project-file').setInputFiles({name:'teste.audiolab',mimeType:'application/json',buffer:Buffer.from(JSON.stringify(value))});
            return outcome;
        }
        const boxes=()=>page.evaluate(()=>[...document.querySelectorAll('#audio-world .device-node:not(.catalog-placement-preview)')].map(el=>({type:[...el.classList].find(name=>name.startsWith('device-type-')).slice(12),left:el.offsetLeft,right:el.offsetLeft+el.offsetWidth,top:el.offsetTop,bottom:el.offsetTop+el.offsetHeight})));

        // A v1 project whose 590 px turntable sat right next to an amplifier: at 760 px they would overlap.
        assert.equal(await importProject(project(1,[device('a','turntable',600,300),device('b','integratedCompact',1200,300)])),true,'v1 projects must still open');
        const [deck,amp]=await boxes().then(list=>['turntable','integratedCompact'].map(type=>list.find(item=>item.type===type)));
        assert(deck&&amp,'both units restored');
        assert.equal(deck.right-deck.left,760,'turntable uses the standard width');
        assert(deck.right<=amp.left+1||deck.left>=amp.right-1||deck.bottom<=amp.top+1||deck.top>=amp.bottom-1,`migrated turntable must not overlap its neighbour ${JSON.stringify({deck,amp})}`);
        const status=await page.locator('#project-save-status').textContent();

        // A project from a future release is refused with a clear message, and the open project stays.
        assert.equal(await importProject(project(99,[device('c','cdPlayer',400,200)])),false,'newer formats must be refused');
        assert.match(await page.locator('#project-save-status').textContent(),/versão mais nova/);
        assert.equal((await boxes()).length,2,'refused import keeps the current project');
        assert(status.length>0);

        // Uncaught errors become a dismissible notice.
        await page.evaluate(()=>setTimeout(()=>{throw new Error('falha de teste');}));
        const notice=page.locator('.app-error-notice');
        await notice.waitFor({timeout:2000});
        assert.match(await notice.textContent(),/falha de teste/);
        await notice.locator('.app-error-close').click();
        assert.equal(await notice.count(),0);
        assert.deepEqual(errors.filter(message=>message!=='falha de teste'),[],'no unexpected page errors');
        await context.close();

        // Offline: once the worker has cached the app, a reload without network still starts the studio.
        // Automated browsers skip registration, so present this page as a regular one.
        const offline=await browser.newContext({viewport:{width:1440,height:1000}}),offlinePage=await offline.newPage();
        await offlinePage.addInitScript(()=>Object.defineProperty(Navigator.prototype,'webdriver',{get:()=>false}));
        require('./helpers/studio-entry.cjs')(offlinePage);
        await offlinePage.goto(app.url);
        // offline.js hands the worker every file of the first visit; wait until it reports them cached.
        // (Polled from Node: waitForFunction would treat the async check's promise as already true.)
        const cached=()=>offlinePage.evaluate(async()=>{
            const loaded=performance.getEntriesByType('resource').map(entry=>entry.name).filter(name=>name.startsWith(location.origin));
            return !!navigator.serviceWorker.controller&&(await Promise.all([location.href,...loaded].map(name=>caches.match(name)))).every(Boolean);
        });
        for(const started=Date.now();!await cached();await offlinePage.waitForTimeout(250))assert(Date.now()-started<30000,'the service worker must cache the first visit');
        await offline.setOffline(true);
        const pageErrors=[];offlinePage.on('pageerror',error=>pageErrors.push(error.message));
        await offlinePage.reload();
        await offlinePage.waitForFunction(()=>typeof window.AudioSystemLanguage==='object'&&!!document.querySelector('#workspace-shell'),null,{timeout:15000});
        assert.deepEqual(pageErrors,[],'offline start-up must not throw');
        await offline.close();
        console.log('Robustness checks passed: v1→v2 migration, newer-format refusal, error notices and offline start-up.');
    }finally{await browser.close();await app.close();}
})().catch(error=>{console.error(error);process.exit(1);});
