// Exercises the real audio graph and UI; all app assets are served by Playwright routing.
const {chromium}=require('playwright');
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..');
(async()=>{
    const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--autoplay-policy=no-user-gesture-required']});
    try{
        const page=await browser.newPage({viewport:{width:1600,height:1100},hasTouch:true}),errors=[];
        page.on('pageerror',error=>errors.push(error.message));
        await page.route('**/*',async route=>{
            const url=new URL(route.request().url());
            if(url.hostname==='cdn.tailwindcss.com')return process.env.TAILWIND_SCRIPT_FILE?route.fulfill({contentType:'application/javascript',body:fs.readFileSync(process.env.TAILWIND_SCRIPT_FILE)}):route.continue();
            if(url.hostname!=='127.0.0.1')return route.abort();
            const file=path.resolve(root,'.'+decodeURIComponent(url.pathname==='/'?'/index.html':url.pathname));
            if(!file.startsWith(root+path.sep)||!fs.existsSync(file))return route.fulfill({status:404,body:''});
            let body=fs.readFileSync(file);
            if(file===path.join(root,'script.js')){
                const source=body.toString(),marker='        renderVisuals();',index=source.lastIndexOf(marker);
                assert(index>0);body=source.slice(0,index)+'window.__signal={findTargetPortNear,centerDeviceSet,createDevice,selectDevice,deleteDevice,connectProjectPorts,toggleDevicePower,updateSignalHistory,names:DEVICE_NAMES,appState,records:signalHistoryRecords};\n'+source.slice(index);
            }
            const ext=path.extname(file),mime={'.html':'text/html','.js':'application/javascript','.css':'text/css','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg','.json':'application/json'};
            return route.fulfill({contentType:mime[ext]||'application/octet-stream',body});
        });
        require('./helpers/studio-entry.cjs')(page);
        await page.goto('http://127.0.0.1:9876/');
        await page.locator('#headphone-calibration-skip').click();
        await page.getByRole('button',{name:'Agora não',exact:true}).click();
        async function assertCatalogVisible(){
            await page.waitForTimeout(500);
            // The dock slides in after load; give it time on a busy machine before measuring.
            await page.waitForFunction(()=>{const el=document.querySelector('#equipment-catalog');return el&&getComputedStyle(el).visibility==='visible'&&!el.inert;},null,{timeout:5000}).catch(()=>{});
            const state=await page.locator('#equipment-catalog').evaluate(el=>{const r=el.getBoundingClientRect(),canvas=document.querySelector('#canvas').getBoundingClientRect();return {visible:getComputedStyle(el).visibility,inert:el.inert,left:r.left,top:r.top,width:r.width,height:r.height,canvasBottom:canvas.bottom};});
            // The catalog is a dock along the bottom edge; the canvas ends where it begins.
            assert.equal(state.visible,'visible');assert.equal(state.inert,false);assert(state.width>0&&state.height>0&&state.left>=0,JSON.stringify(state));assert(state.canvasBottom<=state.top+1,JSON.stringify(state));
            assert.equal(await page.locator('#catalog-sidebar-toggle,#catalog-sidebar-pin,.mobile-catalog-close,[data-mobile-panel=catalog]').count(),0);
        }
        await assertCatalogVisible();
        const glass=await page.locator('.catalog-search').evaluate(el=>{const css=getComputedStyle(el);return {background:css.backgroundColor,filter:css.backdropFilter};});
        assert.match(glass.background,/^(rgba\(|color\()/,'search background must be translucent');
        assert.notEqual(glass.filter,'none','search must blur its backdrop');

        for(const width of [1600,390]){
            await page.setViewportSize({width,height:900});
            const search=page.locator('#equipment-search');assert(await search.isVisible());
            await search.fill('CD');await search.press('Escape');assert.equal(await search.inputValue(),'');
            await page.locator('#app-topbar').click({position:{x:8,y:8}});assert(await search.isVisible(),'search stays expanded after blur');
        }

        // Toolbar actions must share the same vertical center at desktop and mobile widths.
        for(const width of [1600,800,390]){
            await page.setViewportSize({width,height:900});
            const boxes=await Promise.all(['#export-project','#import-project','.app-settings>summary'].map(selector=>page.locator(selector).boundingBox()));
            assert(boxes.every(Boolean),'project and settings buttons must be visible');
            const centers=boxes.map(box=>box.y+box.height/2);
            assert(Math.max(...centers)-Math.min(...centers)<2,`toolbar button centers differ: ${centers}`);
            assert(boxes[0].x+boxes[0].width<=boxes[1].x+1 && boxes[1].x+boxes[1].width<=boxes[2].x+1,'toolbar buttons must not overlap');
            const gaps=[boxes[1].x-(boxes[0].x+boxes[0].width),boxes[2].x-(boxes[1].x+boxes[1].width)];
            assert(Math.abs(gaps[0]-gaps[1])<1,`toolbar spacing must be even: ${gaps}`);
        }
        await page.setViewportSize({width:1600,height:1100});
        await page.evaluate(()=>{__signal.createDevice('spkElectrostatic',200,200,'regression-speaker');__signal.selectDevice('regression-speaker');});
        const panel=page.locator('#inspector');await panel.waitFor({state:'visible'});await page.waitForTimeout(700);
        for(const id of ['listening-solo','listening-mute']){
            const button=page.locator('#'+id), before=await button.getAttribute('aria-pressed');
            await button.evaluate(el=>{window.__regressionButton=el;window.__regressionAnimation=document.querySelector('#inspector').getAnimations().map(a=>a.currentTime);});
            await button.click();
            assert.equal(await button.getAttribute('aria-pressed'),String(before!=='true'));
            assert(await button.evaluate(el=>el===window.__regressionButton),'toggle must not recreate the panel controls');
            assert(await panel.isVisible(),'panel must remain visible after toggle');
            assert.equal(await panel.evaluate(el=>el.getAnimations().filter(a=>a.animationName==='inspector-elastic-fill'&&a.playState==='running').length),0,'toggle must not replay the opening animation');
        }
        // Bring the unit into view before dragging it; the default view may not include it.
        await page.evaluate(()=>__signal.centerDeviceSet([__signal.appState.project.devices['regression-speaker']]));await page.waitForTimeout(700);
        const device=page.locator('#regression-speaker'),box=await device.boundingBox();
        await page.mouse.move(box.x+box.width/2,box.y+12);await page.mouse.down();
        await page.mouse.move(box.x+box.width/2+35,box.y+30,{steps:5});
        assert.equal(await panel.isVisible(),false,'panel must be hidden during device drag');
        const layerOrder=await page.evaluate(()=>({cables:Number(getComputedStyle(document.querySelector('#cables-layer')).zIndex),dragged:Number(getComputedStyle(document.querySelector('.device-node.equipment-dragging')).zIndex)}));
        assert(layerOrder.cables>layerOrder.dragged,'cables must remain in front of dragged equipment');

        await page.mouse.up();await page.waitForTimeout(100);
        assert(await panel.isVisible(),'panel must return after dropping the selected device');
        await page.evaluate(()=>__signal.deleteDevice(__signal.appState.project.devices['regression-speaker']));
        await page.locator('#canvas').click({position:{x:600,y:600}});await page.keyboard.press('Escape');await page.waitForTimeout(3500);await assertCatalogVisible();
        const result=await page.evaluate(()=>{
            const before=Object.keys(__signal.appState.project.devices).length;
            const preview=__signal.createDevice('preClassic',0,0,null,true);preview.el.hidden=false;
            const size=[preview.el.offsetWidth,preview.el.offsetHeight],noRegistration=Object.keys(__signal.appState.project.devices).length===before;
            preview.el.remove();
            const failures=[];for(const type of Object.keys(__signal.names)){try{const candidate=__signal.createDevice(type,0,0,null,true);candidate.el.hidden=false;if(!candidate.el.offsetWidth||!candidate.el.offsetHeight)failures.push(type+': empty');candidate.el.remove();}catch(error){failures.push(type+': '+error.message);}}
            return {size,noRegistration,failures};
        });
        assert.deepEqual(result.failures,[]);assert.deepEqual(result.size,[760,240]);assert(result.noRegistration,'preview must not add a device');
        const favorite=page.locator('.catalog-item[data-template="preClassic"] .catalog-favorite');
        await favorite.click();assert.equal(await favorite.getAttribute('aria-pressed'),'true');
        assert.equal(await page.locator('.catalog-quick-access .catalog-item[data-template="preClassic"]').count(),1);
        const card=page.locator('.catalog-item[data-template="preClassic"]').filter({has:page.locator('.catalog-favorite')});
        await card.scrollIntoViewIfNeeded();const a=await card.boundingBox(),canvas=await page.locator('#canvas').boundingBox();
        await page.mouse.move(a.x+a.width/2,a.y+a.height/2);await page.mouse.down();await page.mouse.move(canvas.x+canvas.width/2,canvas.y+canvas.height/2,{steps:5});
        assert.equal(await page.locator('.catalog-placement-preview').count(),1);await page.mouse.up();
        assert.equal(await page.locator('.catalog-placement-preview').count(),0);assert.equal(await page.locator('.catalog-quick-access .catalog-item[data-template="preClassic"]').count(),1);
        await page.evaluate(()=>{const key='audio-system-interface-preferences';localStorage.setItem(key,JSON.stringify({...JSON.parse(localStorage.getItem(key)||'{}'),catalogPinned:false}));});
        await page.reload();await assertCatalogVisible();
        // Favourites live behind the dock's star button.
        await page.locator('[data-setup-category="favorites"]').click();await page.waitForSelector('.catalog-quick-access .catalog-item[data-template="preClassic"]');
        assert.equal(await page.locator('.catalog-item[data-template="preClassic"] .catalog-favorite').getAttribute('aria-pressed'),'true');
        await page.locator('[data-setup-all]').click();await page.locator('.catalog-item[data-template="preClassic"] .catalog-favorite').click();
        assert.equal(await page.locator('.catalog-quick-access .catalog-item[data-template="preClassic"]').count(),0);
        await page.setViewportSize({width:390,height:844});await assertCatalogVisible();if(await page.locator('[data-mobile-panel=properties]').getAttribute('aria-expanded')==='true')await page.locator('[data-mobile-panel=properties]').click();await page.screenshot({path:'/tmp/permanent-catalog-mobile.png'});
        const mobileCard=page.locator('.catalog-item[data-template="preClassic"]').filter({has:page.locator('.catalog-favorite')});await mobileCard.scrollIntoViewIfNeeded();
        await mobileCard.locator('span').last().tap();assert.equal(await page.locator('.catalog-preview-actions').count(),1);assert.equal(await page.locator('.catalog-placement-preview').count(),1);
        await page.locator('[data-preview-cancel]').click();assert.equal(await page.locator('.catalog-placement-preview').count(),0);
        await mobileCard.scrollIntoViewIfNeeded();await mobileCard.locator('span').last().tap();await page.locator('[data-preview-confirm]').click();assert.equal(await page.locator('.catalog-preview-actions').count(),0);
        // Narrow windows keep the 1280 px desktop workspace and scroll; measure from the page origin.
        for(const width of [800,1200,1600]){await page.setViewportSize({width,height:1100});await page.evaluate(()=>scrollTo(0,0));await assertCatalogVisible();}
        await page.screenshot({path:'/tmp/permanent-catalog-desktop.png'});
        assert.equal(await page.locator('#frame-selection').count(),0);assert.equal(await page.locator('#fit-selection').count(),1);assert.equal(await page.locator('#center-devices,#fit-canvas').count(),0);
        assert.equal(await page.locator('#equipment-sound-volume').count(),1);
        assert.deepEqual(errors,[]);console.log('Quality of life: true-sized preview without device creation, persisted favorites, frame button and separate sound control passed.');
    }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
