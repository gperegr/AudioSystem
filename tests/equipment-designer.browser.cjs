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
                assert(index>0);body=source.slice(0,index)+'window.__signal={selectDevice,createDevice,deleteDevice,connectProjectPorts,projectCapture,restoreLocalProject,appState,designLibrary,designerState:()=>({draft:designerDraft,scale:designerScale})};\n'+source.slice(index);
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
        await dialog.locator('.designer-option[data-field="height"][data-value="85"]').click();
        await dialog.locator('[data-designer-next]').click();
        await dialog.locator('.designer-option[data-field="screen.kind"][data-value="led"]').click();
        await dialog.locator('input[data-field="controls"][value="bass"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="treble"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="balance"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="selector"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="mute"]').uncheck();
        await dialog.locator('input[data-field="controls"][value="direct"]').uncheck();
        await dialog.locator('[data-designer-next]').click();
        assert.equal(await dialog.locator('input[data-field="ports"][value="line0"]').isDisabled(),true,'required connections stay fitted');
        for(const port of ['line2','phono','sub','phones'])await dialog.locator(`input[data-field="ports"][value="${port}"]`).setChecked(false);
        await page.waitForFunction(()=>document.querySelectorAll('.equipment-designer-preview .device-node .designed-block').length===8&&!document.querySelector('.equipment-designer-preview [data-block="p:phones"]'),null,{timeout:5000}).catch(()=>{});
        const blueprint=await page.evaluate(()=>{const stage=document.querySelector('.equipment-designer-preview');return {blueprint:stage.classList.contains('is-blueprint'),hidden:getComputedStyle(stage.querySelector('.device-node')).visibility,drawn:stage.querySelectorAll('.designer-blueprint .blueprint-block').length,
            keys:stage.querySelectorAll('.device-node [data-block="c:sources"] [data-integrated-source]').length,drawnKeys:stage.querySelectorAll('.designer-blueprint [data-block="c:sources"] .blueprint-key').length};});
        assert.deepEqual(blueprint,{blueprint:true,hidden:'hidden',drawn:8,keys:2,drawnKeys:2},'structure steps show a blueprint; input keys follow the fitted inputs');

        // Parts never overlap on screen; they can be dragged on the grid, moved with the keyboard and resized.
        const rects=()=>page.evaluate(()=>[...document.querySelectorAll('.equipment-designer-preview .device-node .designed-block')].map(node=>{const r=node.getBoundingClientRect();return {key:node.dataset.block,x:r.x,y:r.y,w:r.width,h:r.height};}));
        const assertNoOverlap=async label=>{
            const list=await rects();
            for(const a of list)for(const b of list)if(a!==b)assert(!(a.x<b.x+b.w-.5&&b.x<a.x+a.w-.5&&a.y<b.y+b.h-.5&&b.y<a.y+a.h-.5),`${label}: ${a.key} overlaps ${b.key}`);
        };
        await assertNoOverlap('default');
        const handle=key=>dialog.locator(`.designer-handle[data-block="${key}"]`);
        const volumeBox=await handle('c:volume').boundingBox(),screenBox=await handle('screen').boundingBox();
        await page.mouse.move(volumeBox.x+volumeBox.width/2,volumeBox.y+volumeBox.height/2);await page.mouse.down();
        await page.mouse.move(screenBox.x+screenBox.width/2,screenBox.y+screenBox.height/2,{steps:6});
        assert.equal(await handle('c:volume').evaluate(node=>node.classList.contains('is-invalid')),true,'an occupied cell is marked while dragging');
        await page.mouse.up();
        assert.match(await dialog.locator('[data-designer-status]').textContent(),/não podem se sobrepor/);
        // Find a part with a free cell at least three cells away, and drag it there.
        const free=await page.evaluate(()=>{
            const {draft,scale}=__signal.designerState(),shape=EquipmentDesigner.layout(draft);
            for(const from of shape.blocks){
                const own={x:Math.round((from.x-shape.area.x)/shape.grid),y:Math.round((from.y-shape.area.y)/shape.grid)};
                for(let y=0;y<40;y++)for(let x=0;x<120;x++)if(Math.hypot(x-own.x,y-own.y)>2&&EquipmentDesigner.canPlace(draft,from.key,{x,y}))return {key:from.key,x,y,scale,grid:shape.grid,from,area:shape.area};
            }
            return null;
        });
        assert(free,'some part has a free cell to move to');
        const start=await handle(free.key).boundingBox(),dx=(free.area.x+free.x*free.grid-free.from.x)*free.scale,dy=(free.area.y+free.y*free.grid-free.from.y)*free.scale;
        await page.mouse.move(start.x+start.width/2,start.y+start.height/2);await page.mouse.down();
        await page.mouse.move(start.x+start.width/2+dx,start.y+start.height/2+dy,{steps:8});await page.mouse.up();
        assert.deepEqual(await page.evaluate(key=>__signal.designerState().draft.layout[key],free.key),{x:free.x,y:free.y},'a valid drop pins the part to its grid cell');
        assert.doesNotMatch(await dialog.locator('[data-designer-status]').textContent(),/sobrepor/,'a successful move clears the warning');
        await page.waitForTimeout(100);await assertNoOverlap('after drag');
        await page.waitForFunction(key=>document.querySelector(`.designer-handle[data-block="${key}"]`)?.getAttribute('aria-pressed')==='true',free.key);
        await handle(free.key).focus();await page.keyboard.press('ArrowDown');await page.keyboard.press('ArrowLeft');await page.waitForTimeout(100);
        await assertNoOverlap('after keyboard');
        assert.equal(await page.evaluate(()=>document.activeElement?.dataset.block),free.key,'focus stays on the moved part');
        await dialog.locator('[data-designer-reset]').click();await page.waitForTimeout(100);
        assert.deepEqual(await page.evaluate(()=>__signal.designerState().draft.layout),{},'reorganizing clears every pinned position');
        // Knobs and keys resize between 70% and 150%, as long as the front has room.
        await handle('c:sources').click();
        const size=dialog.locator('input[data-designer-size="sources"]');
        assert.equal(await size.getAttribute('min'),'70');assert.equal(await size.getAttribute('max'),'150');
        const before=(await handle('c:sources').boundingBox()).width;
        await size.fill('120');await size.dispatchEvent('change');await page.waitForTimeout(150);
        const after=(await handle('c:sources').boundingBox()).width;
        assert(after>before,'a larger size grows the keys');
        await assertNoOverlap('after resize');

        // Materials and styles come last, on the real finish.
        await dialog.locator('[data-designer-next]').click();
        await dialog.locator('.designer-option[data-field="material"][data-value="champagne"]').click();
        await dialog.locator('.designer-option[data-field="screen.color"][data-value="green"]').click();
        await page.waitForFunction(()=>{const stage=document.querySelector('.equipment-designer-preview');return !stage.classList.contains('is-blueprint')&&stage.querySelector('.device-node')?.dataset.designMaterial==='champagne'&&!stage.querySelector('.designer-blueprint');},null,{timeout:5000});
        const preview=await page.evaluate(()=>{const el=document.querySelector('.equipment-designer-preview .device-node');return {design:el?.dataset.designMaterial,screen:!!el?.querySelector('.designed-led'),color:el?.dataset.screenColor,visible:getComputedStyle(el).visibility};});
        assert.deepEqual(preview,{design:'champagne',screen:true,color:'green',visible:'visible'},'the finish step shows the real unit with every choice');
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
