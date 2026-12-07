// Performance budget: a still scene must let the visual loop rest, and pan/zoom/drag with
// connected equipment is measured at 4x CPU throttling. Prints the measurements for comparison.
const {chromium}=require('playwright');
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..');
const DEVICES=['cdPlayer','integratedBlue','eqStudio','crossover','floorCoax','floorCoax','benchMeter','headphoneAmp','hpStudio','tapeDeck'];
(async()=>{
    const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||'/usr/bin/chromium',headless:true,args:['--no-sandbox']});
    try{
        const page=await browser.newPage({viewport:{width:1600,height:1000}}),errors=[];
        page.on('pageerror',error=>errors.push(error.message));
        await page.route('**/*',async route=>{
            const url=new URL(route.request().url());
            if(url.hostname!=='127.0.0.1')return route.abort();
            const file=path.resolve(root,'.'+decodeURIComponent(url.pathname==='/'?'/index.html':url.pathname));
            if(!file.startsWith(root+path.sep)||!fs.existsSync(file))return route.fulfill({status:404,body:''});
            let body=fs.readFileSync(file);
            if(file===path.join(root,'script.js')){
                const source=body.toString(),marker='        renderVisuals();',index=source.lastIndexOf(marker);
                assert(index>0);body=source.slice(0,index)+'window.__perf={createDevice,appState,connectProjectPorts,getPortCompatibility,updateCables,selectDevice};\n'+source.slice(index);
            }
            const ext=path.extname(file),mime={'.html':'text/html','.js':'application/javascript','.css':'text/css','.svg':'image/svg+xml','.png':'image/png','.webp':'image/webp','.json':'application/json','.mp3':'audio/mpeg'};
            return route.fulfill({contentType:mime[ext]||'application/octet-stream',body});
        });
        require('./helpers/studio-entry.cjs')(page);
        await page.goto('http://127.0.0.1:9876/');
        await page.locator('#headphone-calibration-skip').click({timeout:20000});
        await page.getByRole('button',{name:'Agora não',exact:true}).click();
        assert.equal(await page.locator('script[src*="cdn.tailwindcss.com"]').count(),0,'Tailwind is precompiled, not compiled in the browser');

        const ids=await page.evaluate(types=>{
            const S=__perf,made=[];
            types.forEach((type,i)=>{const before=new Set(Object.keys(S.appState.project.devices));S.createDevice(type,300+(i%5)*720,250+Math.floor(i/5)*650);made.push(Object.keys(S.appState.project.devices).find(id=>!before.has(id)));});
            const D=S.appState.project.devices;let cables=0;
            for(let i=0;i<made.length-1;i++){
                const a=D[made[i]],b=D[made[i+1]];let linked=0;
                for(const out of a.el.querySelectorAll('.port[data-io="out"]'))for(const input of b.el.querySelectorAll('.port[data-io="in"]')){
                    if(linked>=2||out.classList.contains('connected')||input.classList.contains('connected'))continue;
                    if(S.getPortCompatibility(out,input).compatible&&a.nodes[out.dataset.node]&&b.nodes[input.dataset.node]){try{S.connectProjectPorts(a,out.dataset.node,b,input.dataset.node);linked++;cables++;}catch{}}
                }
            }
            S.updateCables();S.selectDevice(D[made[1]]);return {made,cables};
        },DEVICES);
        assert(ids.cables>=8,'the scene has connected cables');

        const cdp=await page.context().newCDPSession(page);
        await cdp.send('Performance.enable');
        const metrics=async()=>Object.fromEntries((await cdp.send('Performance.getMetrics')).metrics.map(item=>[item.name,item.value]));
        const countFrames=ms=>page.evaluate(ms=>new Promise(resolve=>{
            // Count the app's own animation frames by wrapping requestAnimationFrame briefly.
            const original=window.requestAnimationFrame;let frames=0;
            window.requestAnimationFrame=callback=>original(time=>{frames++;callback(time);});
            setTimeout(()=>{window.requestAnimationFrame=original;resolve(frames);},ms);
        }),ms);

        // Idle: no input, no audio. Allow the settle period to pass first.
        await page.mouse.move(5,500);await page.waitForTimeout(2500);
        const idleBefore=await metrics(),idleFrames=await countFrames(4000),idleAfter=await metrics();
        const idle={framesPerSecond:+(idleFrames/4).toFixed(1),styleRecalcsPerSecond:+((idleAfter.RecalcStyleCount-idleBefore.RecalcStyleCount)/4).toFixed(1),layoutsPerSecond:+((idleAfter.LayoutCount-idleBefore.LayoutCount)/4).toFixed(1)};

        // Interaction at 4x CPU throttling: pan the view, zoom, then drag two connected devices.
        await cdp.send('Emulation.setCPUThrottlingRate',{rate:4});
        await page.evaluate(()=>{window.__frames=[];let last=performance.now();const tick=time=>{__frames.push(time-last);last=time;if(__frames.length<4000)requestAnimationFrame(tick);};requestAnimationFrame(tick);});
        const start=await metrics(),canvas=await page.locator('#canvas').boundingBox();
        await page.mouse.move(canvas.x+canvas.width*.5,canvas.y+canvas.height*.92);await page.mouse.down();
        for(let step=0;step<50;step++)await page.mouse.move(canvas.x+canvas.width*.5-step*5,canvas.y+canvas.height*.92-step*2);
        await page.mouse.up();
        for(let step=0;step<12;step++){await page.mouse.wheel(0,step<6?-120:120);await page.waitForTimeout(30);}
        for(const id of ids.made.slice(1,3)){
            const box=await page.locator('#'+id).boundingBox();if(!box)continue;
            await page.mouse.click(box.x+30,box.y+12);await page.waitForTimeout(100);
            await page.mouse.move(box.x+30,box.y+12);await page.mouse.down();
            for(let step=0;step<40;step++)await page.mouse.move(box.x+30+step*6,box.y+12+step*2);
            await page.mouse.up();await page.waitForTimeout(300);
        }
        const end=await metrics();
        await cdp.send('Emulation.setCPUThrottlingRate',{rate:1});
        const frames=await page.evaluate(()=>{const sorted=__frames.slice(2).sort((a,b)=>a-b),at=p=>sorted[Math.floor(sorted.length*p)]||0;return {median:+at(.5).toFixed(1),p90:+at(.9).toFixed(1),p99:+at(.99).toFixed(1)};});
        const interaction={mainThreadSeconds:+(end.TaskDuration-start.TaskDuration).toFixed(2),styleSeconds:+(end.RecalcStyleDuration-start.RecalcStyleDuration).toFixed(2),styleRecalcs:end.RecalcStyleCount-start.RecalcStyleCount,frameMs:frames};

        console.log(JSON.stringify({devices:DEVICES.length,cables:ids.cables,idle,interaction},null,2));
        assert.deepEqual(errors,[]);
        // A still scene must not redraw every frame (it ran at 60+ fps before the adaptive loop).
        assert(idle.framesPerSecond<=15,`idle visual loop should rest, got ${idle.framesPerSecond} frames/s`);
        assert(idle.styleRecalcsPerSecond<=5,`idle displays should not restyle the page, got ${idle.styleRecalcsPerSecond}/s`);
        console.log('Performance: idle scene rests and interaction metrics were recorded.');
    }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
