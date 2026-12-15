// Equipment designer: create a unit in the step editor, place it, wire it, save and restore it, then delete the model.
const {chromium}=require('playwright');
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const root=path.resolve(__dirname,'..');
(async()=>{
    const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox','--autoplay-policy=no-user-gesture-required']});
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
                assert(index>0);body=source.slice(0,index)+'window.__signal={selectDevice,createDevice,deleteDevice,connectProjectPorts,projectCapture,restoreLocalProject,appState,designLibrary};\n'+source.slice(index);
            }
            const ext=path.extname(file),mime={'.html':'text/html','.js':'application/javascript','.css':'text/css','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg','.json':'application/json','.webp':'image/webp'};
            return route.fulfill({contentType:mime[ext]||'application/octet-stream',body});
        });
        require('./helpers/studio-entry.cjs')(page);
        await page.goto('http://127.0.0.1:9876/');
        await page.locator('#headphone-calibration-skip').click();
        await page.getByRole('button',{name:'Agora não',exact:true}).click();

        // Step editor: type, name and brand, then a width that cannot hold the parts is unavailable.
        await page.locator('.designer-create-tile').click();
        const dialog=page.locator('.equipment-designer-dialog');
        await dialog.waitFor({state:'visible'});
        await dialog.locator('.designer-base[data-value="preamp"]').click();
        await dialog.locator('input[data-field="name"]').fill('Prisma P1');
        await dialog.locator('input[data-field="brand"]').fill('Orbe');
        await dialog.locator('[data-designer-next]').click();
        assert.equal(await dialog.locator('.designer-option[data-field="width"][data-value="215"]').isDisabled(),true,'a narrow front that cannot hold the parts is unavailable');
        await dialog.locator('.designer-option[data-field="material"][data-value="champagne"]').click();
        await dialog.locator('.designer-option[data-field="height"][data-value="85"]').click();
        await dialog.locator('[data-designer-next]').click();
        await dialog.locator('.designer-option[data-field="screen.kind"][data-value="led"]').click();
        await dialog.locator('.designer-option[data-field="screen.color"][data-value="green"]').click();
        await dialog.locator('input[data-field="controls"][value="bass"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="treble"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="balance"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="selector"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="mute"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="direct"]').uncheck();
        await dialog.locator('[data-designer-next]').click();
        assert.equal(await dialog.locator('input[data-field="ports"][value="line0"]').isDisabled(),true,'required connections stay fitted');
        for(const port of ['line2','phono','sub','phones'])await dialog.locator(`input[data-field="ports"][value="${port}"]`).setChecked(false);
        const preview=await page.evaluate(()=>{const el=document.querySelector('.equipment-designer-preview .device-node');return {design:el?.dataset.designMaterial,screen:!!el?.querySelector('.designed-led'),rows:el?.dataset.designRows};});
        assert.deepEqual(preview,{design:'champagne',screen:true,rows:'2'},'the preview follows every choice');
        assert.equal(await dialog.locator('[data-designer-save]').isDisabled(),false,await dialog.locator('[data-designer-status]').textContent());
        await dialog.locator('[data-designer-save]').click();
        await dialog.waitFor({state:'hidden'});

        // The personal library keeps the model and the catalogue offers it.
        const id=await page.evaluate(()=>[...__signal.designLibrary.keys()][0]);
        assert.match(id,/^design_/);
        const tile=page.locator(`.catalog-item[data-template="design:${id}"]`);
        assert.equal(await tile.isVisible(),true);
        assert.match(await tile.textContent(),/Orbe Prisma P1/);
        const stored=await page.evaluate(()=>JSON.parse(localStorage.getItem('audio-lab-equipment-designs-v1')));
        assert.equal(stored.designs[0].name,'Prisma P1');

        // Placed units keep the base's signal rules: a CD player feeds the designed preamp.
        const placed=await page.evaluate(id=>{
            __signal.createDevice('cdPlayer',80,80,'cd');__signal.createDevice('design:'+id,80,300,'pre');
            const cd=__signal.appState.project.devices.cd,pre=__signal.appState.project.devices.pre;
            __signal.connectProjectPorts(cd,'outL',pre,'line0L');__signal.connectProjectPorts(cd,'outR',pre,'line0R');
            const face=pre.el.querySelector('.designed-face');
            return {type:pre.type,label:pre.el.getAttribute('aria-label'),width:pre.el.offsetWidth,height:pre.el.offsetHeight,
                faceVisible:face.getClientRects().length>0,ports:[...face.querySelectorAll('.port')].map(port=>port.dataset.node),
                hiddenOriginal:[...pre.el.querySelectorAll('.designed-original')].every(node=>!node.getClientRects().length),
                knob:pre.el.querySelector('[data-integrated-knob="volume"]').dataset.knobModel,connections:__signal.appState.project.connections.length};
        },id);
        assert.equal(placed.type,'preDisplay');
        assert.match(placed.label,/^Orbe Prisma P1/);
        assert.deepEqual([placed.width,placed.height],[760,150]);
        assert(placed.faceVisible&&placed.hiddenOriginal);
        assert.deepEqual(placed.ports.sort(),['line0L','line0R','line1L','line1R','preL','preR'].sort());
        assert.equal(placed.knob,'machined');
        assert.equal(placed.connections,2);
        const inspector=await page.evaluate(()=>{__signal.selectDevice('pre');return {title:document.querySelector('#inspector-title').textContent,signals:document.querySelector('#port-signal-rows').textContent};});
        assert.equal(inspector.title,'Orbe Prisma P1');
        assert.doesNotMatch(inspector.signals,/phono|Linha 3/i,'the inspector lists only fitted connections');

        // Projects carry the design, so a file opened elsewhere rebuilds the unit and adds the model.
        const restored=await page.evaluate(async id=>{
            const snapshot=__signal.projectCapture();
            const record=snapshot.devices.find(device=>device.id==='pre');
            __signal.designLibrary.delete(id);
            await __signal.restoreLocalProject(JSON.parse(JSON.stringify(snapshot)),null);
            const dev=Object.values(__signal.appState.project.devices).find(item=>item.design);
            return {saved:record.design?.name,rebuilt:dev?.design.name,material:dev?.el.dataset.designMaterial,library:__signal.designLibrary.has(id),connections:__signal.appState.project.connections.length};
        },id);
        assert.deepEqual(restored,{saved:'Prisma P1',rebuilt:'Prisma P1',material:'champagne',library:true,connections:2});

        // Editing reopens the model; deleting asks first and leaves placed units working.
        await page.locator(`.catalog-item[data-template="design:${id}"] .designer-tile-edit`).click();
        await dialog.waitFor({state:'visible'});
        assert.equal(await dialog.locator('#equipment-designer-title').textContent(),'Editar Orbe Prisma P1');
        await dialog.locator('[data-designer-delete]').click();
        await page.locator('#app-confirm-dialog [data-dialog-accept]').click();
        await dialog.waitFor({state:'hidden'});
        assert.equal(await page.locator(`.catalog-item[data-template="design:${id}"]`).count(),0);
        assert.equal(await page.evaluate(()=>Object.values(__signal.appState.project.devices).some(dev=>dev.design)),true);
        assert.deepEqual(errors,[]);
        console.log('Equipment designer: editor, library, placement, wiring, project restore and deletion passed.');
    }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exit(1);});
