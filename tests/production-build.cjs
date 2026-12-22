// Checks the production build the way GitHub Pages serves it: dist/ under a project subpath.
//   npm run build && npm run test:dist
// The other browser suites load the repository sources (some inject hooks into script.js), so they cannot catch
// a file missing from dist/ or broken by minification. Not named *.browser.cjs because it needs dist/ first.
const {chromium}=require('playwright');
const {spawn}=require('node:child_process');
const http=require('node:http'),fs=require('node:fs'),path=require('node:path');
const assert=require('node:assert/strict');

const root=path.resolve(__dirname,'..'),dist=path.join(root,'dist'),base='/AudioSystem/';
const types={'.html':'text/html; charset=utf-8','.js':'application/javascript','.css':'text/css','.json':'application/json','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png','.webp':'image/webp','.ttf':'font/ttf','.mp3':'audio/mpeg'};
// Suites that use the page as it is, without hooks into the sources.
const suites=['robustness.browser.cjs','languages.browser.cjs'];

const missing=[];
const server=http.createServer((request,response)=>{
    const pathname=decodeURIComponent(new URL(request.url,'http://localhost').pathname);
    const file=pathname.startsWith(base)?path.resolve(dist,'./'+pathname.slice(base.length)+(pathname.endsWith('/')?'index.html':'')):'';
    if(!file.startsWith(dist+path.sep)||!fs.existsSync(file)||!fs.statSync(file).isFile()){
        // Browsers ask for this by themselves; the page declares its own icons.
        if(pathname!=='/favicon.ico')missing.push(pathname);
        response.writeHead(404);response.end();return;
    }
    response.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store'});
    fs.createReadStream(file).pipe(response);
});

async function checkShowcase(browser,url){
    const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];
    page.on('pageerror',error=>errors.push(error.message));
    // Tap whatever reaches the speakers, to prove that the minified audio engine makes sound.
    await page.addInitScript(()=>{
        const connect=AudioNode.prototype.connect,taps=[];
        AudioNode.prototype.connect=function(target,...rest){
            if(target instanceof AudioDestinationNode&&target.context instanceof AudioContext){
                const tap=target.context.createAnalyser();connect.call(this,tap);taps.push(tap);
            }
            return connect.call(this,target,...rest);
        };
        window.__outputPeak=()=>Math.max(0,...taps.map(tap=>{const data=new Float32Array(tap.fftSize);tap.getFloatTimeDomainData(data);return Math.max(...data.map(Math.abs));}));
    });
    await page.goto(url);
    for(const scene of await page.locator('[data-home-scene]').all())await scene.click();
    await page.locator('[data-home="showcase"]').click();
    const play=page.locator('#audio-world .device-node [data-source-play]');
    await page.waitForFunction(()=>document.querySelector('#audio-world .device-node [data-source-play][aria-pressed="true"]'),null,{timeout:20000});
    await page.getByRole('button',{name:'Explorar montagem',exact:true}).click();
    // The demo has a beat, so listen for longer than one of its gaps. Paused, the valve amplifier leaves about .001.
    const loudest=async()=>{let peak=0;for(let i=0;i<40;i++){peak=Math.max(peak,await page.evaluate(()=>window.__outputPeak()));await page.waitForTimeout(50);}return peak;};
    const playing=await loudest();
    await play.click();await page.waitForTimeout(500);
    const paused=await loudest();
    // Comparing with the paused level rules out the menu music.
    assert(playing>.02&&paused<.005,`the CD player reaches the speakers ${JSON.stringify({playing,paused})}`);
    await page.waitForLoadState('networkidle');
    // Every image on the page has to decode, including those that scripts add by path.
    const broken=await page.evaluate(()=>[...document.images].filter(image=>image.complete&&image.currentSrc&&!image.naturalWidth).map(image=>image.currentSrc));
    assert.deepEqual(broken,[],'images load');
    assert.deepEqual(errors,[],'no page errors');
    await page.close();
}

const runSuite=(name,url)=>new Promise((resolve,reject)=>{
    const child=spawn(process.execPath,[path.join(__dirname,name)],{stdio:'inherit',env:{...process.env,TEST_BASE_URL:url}});
    child.on('error',reject);
    child.on('exit',code=>code===0?resolve():reject(new Error(`${name} failed against dist/`)));
});

(async()=>{
    assert(fs.existsSync(path.join(dist,'index.html')),'dist/ is missing: run npm run build first');
    await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
    const url=`http://127.0.0.1:${server.address().port}${base}`;
    const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--autoplay-policy=no-user-gesture-required']});
    try{
        await checkShowcase(browser,url);
        for(const name of suites)await runSuite(name,url);
        assert.deepEqual([...new Set(missing)],[],'every requested file is in dist/');
        console.log('Production build checks passed: showcase with sound, offline start-up, languages and no missing files.');
    }finally{await browser.close();server.close();}
})().catch(error=>{console.error(error);process.exit(1);});
