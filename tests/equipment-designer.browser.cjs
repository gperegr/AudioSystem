// Equipment designer: build a unit in the workbench (blueprint, parts list, grid placement with pushing and
// limits, undo), finish it, place it, wire it, save and restore it, update placed units, then delete the model.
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
                assert(index>0);body=source.slice(0,index)+'window.__signal={selectDevice,createDevice,deleteDevice,connectProjectPorts,projectCapture,restoreLocalProject,appState,designLibrary,designerState:()=>({draft:designerDraft,scale:designerScale,phase:designerPhase})};\n'+source.slice(index);
            }
            const ext=path.extname(file),mime={'.html':'text/html','.js':'application/javascript','.css':'text/css','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg','.json':'application/json','.webp':'image/webp'};
            return route.fulfill({contentType:mime[ext]||'application/octet-stream',body});
        });
        require('./helpers/studio-entry.cjs')(page);
        await page.goto('http://127.0.0.1:9876/');
        await page.locator('#headphone-calibration-skip').click();
        await page.getByRole('button',{name:'Agora não',exact:true}).click();
        const dialog=page.locator('.equipment-designer-dialog'),status=dialog.locator('[data-designer-status]');
        const settle=()=>page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
        const draft=()=>page.evaluate(()=>__signal.designerState().draft);
        const rects=()=>page.evaluate(()=>[...document.querySelectorAll('.equipment-designer-preview .device-node .designed-block')].map(node=>{const r=node.getBoundingClientRect();return {key:node.dataset.block,x:r.x,y:r.y,w:r.width,h:r.height};}));
        const assertNoOverlap=async label=>{
            const list=await rects();
            for(const a of list)for(const b of list)if(a!==b)assert(!(a.x<b.x+b.w-.5&&b.x<a.x+a.w-.5&&a.y<b.y+b.h-.5&&b.y<a.y+a.h-.5),`${label}: ${a.key} overlaps ${b.key}`);
        };
        const handle=key=>dialog.locator(`.designer-handle[data-block="${key}"]`);
        // Screen point of the centre of a part placed at a grid cell.
        const cellPoint=(key,cell)=>page.evaluate(({key,cell})=>{
            const {draft,scale}=__signal.designerState(),shape=EquipmentDesigner.layout(draft),block=shape.blocks.find(item=>item.key===key);
            const inner=document.querySelector('.designer-sheet-inner').getBoundingClientRect();
            return {x:inner.left+(shape.area.x+cell.x*shape.grid+block.w/2)*scale,y:inner.top+(shape.area.y+cell.y*shape.grid+block.h/2)*scale};
        },{key,cell});
        const centre=async key=>{const box=await handle(key).boundingBox();return {x:box.x+box.width/2,y:box.y+box.height/2};};

        // 1. Base: type, name, brand and size. Sizes that cannot hold the parts are unavailable.
        await page.locator('.designer-create-tile').click();
        await dialog.waitFor({state:'visible'});
        assert(await page.evaluate(()=>document.querySelector('.equipment-designer-dialog').getBoundingClientRect().width>1500),'the workbench fills the window');
        await dialog.locator('.designer-base[data-value="preamp"]').click();
        await dialog.locator('input[data-field="name"]').fill('Prisma P1');
        await dialog.locator('input[data-field="brand"]').fill('Orbe');
        assert.equal(await dialog.locator('.designer-option[data-field="width"][data-value="215"]').isDisabled(),true,'a narrow front that cannot hold the parts is unavailable');
        assert.match(await dialog.locator('.designer-option[data-field="width"][data-value="215"]').getAttribute('title'),/Não cabe/);
        await dialog.locator('.designer-option[data-field="height"][data-value="85"]').click();
        await dialog.locator('[data-designer-next]').click();

        // 2. Build: a blueprint, parts added and removed from the list; input keys follow the inputs.
        assert.equal(await page.evaluate(()=>__signal.designerState().phase),1);
        for(const key of ['c:bass','c:treble','c:balance','c:mute','c:direct','p:phono','p:phones'])await dialog.locator(`.designer-parts [data-designer-remove="${key}"]`).click();
        await dialog.locator('.designer-part[data-screen="led"]').click();
        await settle();
        const blueprint=await page.evaluate(()=>{const stage=document.querySelector('.equipment-designer-preview');return {blueprint:stage.classList.contains('is-blueprint'),hidden:getComputedStyle(stage.querySelector('.device-node')).visibility,drawn:stage.querySelectorAll('.designer-blueprint .blueprint-block').length,
            keys:stage.querySelectorAll('.device-node [data-block^="c:sources."] [data-integrated-source]').length,drawnKeys:stage.querySelectorAll('.designer-blueprint [data-block^="c:sources."] .blueprint-key').length,led:!!stage.querySelector('.device-node .designed-led'),
            captions:[...stage.querySelectorAll('.designer-blueprint [data-block^="c:sources."] .blueprint-caption')].map(node=>node.textContent)};});
        assert.deepEqual(blueprint,{blueprint:true,hidden:'hidden',drawn:9,keys:2,drawnKeys:2,led:true,captions:['LINHA 1','LINHA 2'].map(text=>text.charAt(0)+text.slice(1).toLowerCase())},'the build step shows a blueprint; each input key is its own part');
        assert.equal(await dialog.locator('.designer-part[data-part="c:volume"]').getAttribute('data-state'),'locked','required parts cannot be removed');
        await dialog.locator('.designer-part[data-part="p:line2"]').click();await settle();
        assert.equal(await page.locator('.designer-blueprint [data-block^="c:sources."] .blueprint-key').count(),3,'adding an input adds its key');
        await page.keyboard.press('Control+z');await settle();
        assert.equal(await page.locator('.designer-blueprint [data-block^="c:sources."] .blueprint-key').count(),2,'undo removes it again');
        await page.keyboard.press('Control+Shift+z');await settle();
        assert.equal(await page.locator('.designer-blueprint [data-block^="c:sources."] .blueprint-key').count(),3,'redo brings it back');
        await page.keyboard.press('Control+z');await settle();
        await assertNoOverlap('default');

        // Dragging to a free cell shows a green ghost and pins the part; every part keeps its cell from then on.
        const free=await page.evaluate(()=>{
            const {draft}=__signal.designerState(),shape=EquipmentDesigner.layout(draft);
            for(const block of shape.blocks){
                const own={x:Math.round((block.x-shape.area.x)/shape.grid),y:Math.round((block.y-shape.area.y)/shape.grid)},map=EquipmentDesigner.freeCells(draft,block.key);
                for(let y=0;y<map.rows;y++)for(let x=0;x<map.columns;x++)if(map.mask[y*map.columns+x]&&Math.hypot(x-own.x,y-own.y)>3)return {key:block.key,cell:{x,y}};
            }
            return null;
        });
        assert(free,'some part has free room');
        let from=await centre(free.key),to=await cellPoint(free.key,free.cell);
        // Alt drops without guides, so the part lands exactly on the cell under the pointer.
        await page.mouse.move(from.x,from.y);await page.mouse.down();await page.keyboard.down('Alt');await page.mouse.move(to.x,to.y,{steps:8});
        assert.equal(await page.locator('.designer-ghost.is-free').count(),1,'a free drop shows a green ghost');
        assert.match(await page.locator('.designer-ghost.is-free').textContent(),/Solte aqui/);
        assert.equal(await page.locator('.equipment-designer-preview.is-arranging .designer-area').count(),1,'the usable area is outlined while dragging');
        await page.mouse.up();await page.keyboard.up('Alt');await settle();
        let state=await draft();
        assert.deepEqual(state.layout[free.key],free.cell,'the part lands on its grid cell');
        assert.equal(Object.keys(state.layout).length,9,'every part keeps its cell once one is moved');
        await assertNoOverlap('after a free move');
        // Smart guides: near the centre of the usable area a magenta line shows and the part snaps onto it; Alt drops freely.
        const guidePoint=await page.evaluate(key=>{
            const {draft,scale}=__signal.designerState(),shape=EquipmentDesigner.layout(draft),block=shape.blocks.find(item=>item.key===key);
            const inner=document.querySelector('.designer-sheet-inner').getBoundingClientRect();
            return {x:inner.left+(shape.area.x+shape.area.w/2+1.5)*scale,y:inner.top+(block.y+block.h/2)*scale};
        },free.key);
        from=await centre(free.key);
        await page.mouse.move(from.x,from.y);await page.mouse.down();await page.mouse.move(guidePoint.x,guidePoint.y,{steps:8});
        assert(await page.locator('.designer-guide.is-x.is-area').count()>=1,'a guide marks the centre of the front');
        await page.keyboard.down('Alt');await page.mouse.move(guidePoint.x+1,guidePoint.y);
        assert.equal(await page.locator('.designer-guide').count(),0,'Alt hides the guides');
        await page.keyboard.up('Alt');await page.mouse.move(from.x,from.y,{steps:4});await page.mouse.up();await settle();

        // Dropping on another part pushes it (amber ghost plus where the others go), or refuses (red).
        const target=await page.evaluate(()=>{const {draft}=__signal.designerState(),shape=EquipmentDesigner.layout(draft);const b=shape.blocks.find(item=>item.key==='p:line0');return {x:Math.round((b.x-shape.area.x)/shape.grid),y:Math.round((b.y-shape.area.y)/shape.grid)};});
        const outcome=await page.evaluate(({target})=>{const r=EquipmentDesigner.moveBlock(__signal.designerState().draft,'p:pre',target);return r.error?'blocked':r.displaced.length?'push':'free';},{target});
        from=await centre('p:pre');to=await cellPoint('p:pre',target);
        await page.mouse.move(from.x,from.y);await page.mouse.down();await page.mouse.move(to.x,to.y,{steps:8});
        assert.equal(await page.locator(`.designer-ghost.is-${outcome}`).count(),1,`dropping on a part shows the ${outcome} ghost`);
        if(outcome==='push')assert(await page.locator('.designer-ghost.is-displaced').count()>=1,'pushed parts show where they will go');
        await page.mouse.up();await settle();
        await assertNoOverlap('after dropping on a part');
        // Far outside the front the ghost stops at the edge of the usable area.
        from=await centre('p:pre');
        await page.mouse.move(from.x,from.y);await page.mouse.down();await page.mouse.move(from.x+4000,from.y+4000,{steps:10});
        const inside=await page.evaluate(()=>{const g=document.querySelector('.designer-ghost:not(.is-displaced)').getBoundingClientRect(),a=document.querySelector('.designer-area').getBoundingClientRect();return g.left>=a.left-1&&g.top>=a.top-1&&g.right<=a.right+1&&g.bottom<=a.bottom+1;});
        assert.equal(inside,true,'the ghost never leaves the usable area');
        await page.mouse.up();await settle();
        await assertNoOverlap('after the edge');

        // Keyboard: arrows move (pushing), Delete removes an optional part, required ones stay.
        await handle('p:line1').focus();
        await page.keyboard.press('ArrowUp');await page.keyboard.press('ArrowLeft');await settle();
        assert.equal(await page.evaluate(()=>document.activeElement?.dataset.block),'p:line1','focus stays on the moved part');
        await assertNoOverlap('after the keyboard');
        await handle('p:line1').focus();await page.keyboard.press('Delete');await settle();
        assert.equal((await draft()).ports.includes('line1'),false,'Delete removes an optional part');
        await page.keyboard.press('Control+z');await settle();
        await handle('c:volume').focus();await page.keyboard.press('Delete');
        assert.match(await status.textContent(),/obrigatória/);

        // Free size: the inspector's range or the grip at the part's corner.
        await handle('c:sources.1').click();await settle();
        const size=dialog.locator('input[data-designer-size="c:sources.1"]');
        assert.equal(await size.getAttribute('min'),'70');assert.equal(await size.getAttribute('max'),'150');
        const before=(await handle('c:sources.1').boundingBox()).height,other=(await handle('c:sources.0').boundingBox()).height;
        await size.fill('140');await settle();
        assert((await handle('c:sources.1').boundingBox()).height>before,'a larger size grows that key');
        assert.equal((await handle('c:sources.0').boundingBox()).height,other,'and only that key');
        assert.equal(await handle('c:sources.1').locator('.designer-resize').count(),1,'the selected part has a resize grip');
        await handle('power').click();await settle();
        await dialog.locator('input[data-designer-size="power"]').fill('130');await settle();
        assert.equal((await draft()).sizes.power,130,'the power switch can be resized too');
        await assertNoOverlap('after resizing');

        // Dragging an absent part from the list onto the front adds it where it is dropped.
        const item=await dialog.locator('.designer-part[data-part="p:phono"]').boundingBox();
        await page.mouse.move(item.x+item.width/2,item.y+item.height/2);await page.mouse.down();
        const stage=await dialog.locator('.equipment-designer-preview').boundingBox();
        await page.mouse.move(stage.x+stage.width/2,stage.y+stage.height/2,{steps:10});
        assert.equal(await page.locator('.designer-ghost:not(.is-displaced)').count(),1,'the new part shows its ghost');
        const addable=await page.locator('.designer-ghost:is(.is-free,.is-push)').count();
        await page.mouse.up();await settle();
        assert.equal((await draft()).ports.includes('phono'),addable===1,'the dropped part is added when there is room');
        await assertNoOverlap('after adding by drag');
        await dialog.locator('[data-designer-arrange]').click();await settle();
        assert.deepEqual((await draft()).layout,{},'Auto-organizar returns every part to the automatic arrangement');
        for(const key of ['p:phono','p:line2'])if(await dialog.locator(`.designer-parts [data-designer-remove="${key}"]`).count())await dialog.locator(`.designer-parts [data-designer-remove="${key}"]`).click();

        // Legends: an input key can be renamed; the key itself shows the new legend.
        await handle('c:sources.0').click();await settle();
        await dialog.locator('input[data-designer-caption]').fill('tuner');await dialog.locator('input[data-designer-caption]').press('Enter');await settle();
        assert.deepEqual((await draft()).captions,{'c:sources.0':'tuner'});
        assert.equal(await page.locator('.designer-blueprint [data-block="c:sources.0"] .blueprint-caption').textContent(),'tuner','the blueprint shows the new legend');
        assert.equal((await page.locator('.equipment-designer-preview .device-node [data-block="c:sources.0"] button').textContent()).trim(),'tuner','the key shows the new legend');
        // Decoration: free text added from the list, edited, moved freely and removed.
        await dialog.locator('[data-decor-add="text"]').click();await settle();
        await dialog.locator('input[data-decor-text]').fill('STEREO');await settle();
        let decor=(await draft()).decor;
        assert.equal(decor.length,1);assert.equal(decor[0].text,'STEREO');
        assert.equal(await page.locator('.equipment-designer-preview .device-node .designed-decor-item.is-text').textContent(),'STEREO','the front shows the text');
        from=await centre('d:'+decor[0].id);
        await page.mouse.move(from.x,from.y);await page.mouse.down();await page.keyboard.down('Alt');await page.mouse.move(from.x-37,from.y+11,{steps:6});await page.mouse.up();await page.keyboard.up('Alt');await settle();
        const movedDecor=(await draft()).decor[0];
        assert(movedDecor.x<decor[0].x-10&&movedDecor.y>decor[0].y,'decoration moves by the pixel');
        await handle('d:'+decor[0].id).focus();await page.keyboard.press('Delete');await settle();
        assert.equal((await draft()).decor.length,0,'Delete removes the decoration');
        await dialog.locator('[data-decor-add="groove"]').click();await settle();
        await dialog.locator('[data-designer-align="bottom"]').click();await settle();
        decor=(await draft()).decor;
        assert.equal(decor[0].kind,'groove');

        // 3. Specifications: this preamp has no headphone socket, so there is nothing to set yet.
        await dialog.locator('[data-designer-next]').click();
        assert.equal(await page.evaluate(()=>__signal.designerState().phase),2);
        assert.match(await dialog.locator('[data-designer-form]').textContent(),/Adicione uma saída de fones/);
        assert.equal(await page.locator('.designer-handle').count(),0,'parts are not moved while setting specifications');
        // The amplifier's character shows its sound traits; the editor offers a look for it.
        await dialog.locator('.designer-option[data-field="spec.character"][data-value="valve"]').click();
        assert.equal((await draft()).specs.character,'valve');
        assert.equal(await dialog.locator('[data-designer-form] .sonic-profile').count(),1,'the sound traits of the character are shown');
        assert.match(await dialog.locator('[data-designer-look]').textContent(),/Valvulado/);
        await dialog.locator('.designer-option[data-field="spec.character"][data-value="transistor"]').click();

        // 4. Finish: the real unit, with samples for materials and styles.
        await dialog.locator('[data-designer-next]').click();
        await dialog.locator('.designer-option[data-field="material"][data-value="champagne"]').click();
        await dialog.locator('.designer-option[data-field="screen.color"][data-value="green"]').click();
        await page.waitForFunction(()=>{const stage=document.querySelector('.equipment-designer-preview');const node=stage.querySelector('.device-node');return !stage.classList.contains('is-blueprint')&&node?.dataset.designMaterial==='champagne'&&node.dataset.screenColor==='green';},null,{timeout:5000});
        const finish=await page.evaluate(()=>{const el=document.querySelector('.equipment-designer-preview .device-node');return {design:el.dataset.designMaterial,screen:!!el.querySelector('.designed-led'),color:el.dataset.screenColor,visible:getComputedStyle(el).visibility,swatch:!!document.querySelector('.designer-option[data-value="champagne"] .designer-swatch')};});
        assert.deepEqual(finish,{design:'champagne',screen:true,color:'green',visible:'visible',swatch:true},'the finish step shows the real unit with every choice');
        // Palette colours, hardware and a knob's LED ring reach the real unit.
        await dialog.locator('.designer-option[data-field="colors.ring"][data-value="gold"]').click();
        await dialog.locator('.designer-option[data-field="hardware.handles"][data-value="1"]').click();
        await dialog.locator('.designer-option[data-field="hardware.screws"][data-value="1"]').click();
        await page.waitForFunction(()=>document.querySelectorAll('.equipment-designer-preview .device-node .designed-rack-handle').length===2&&document.querySelectorAll('.equipment-designer-preview .device-node .designed-screw').length===4,null,{timeout:5000});
        assert.equal(await page.evaluate(()=>getComputedStyle(document.querySelector('.equipment-designer-preview .device-node')).getPropertyValue('--designed-ring').trim()),'#caa64c','the knob ring colour is applied');
        await handle('c:volume').click();await settle();
        await dialog.locator('.designer-option[data-field="part-ring"][data-value="1"]').click();
        await dialog.locator('.designer-option[data-field="part-led"][data-value="blue"]').click();
        await page.waitForFunction(()=>document.querySelector('.equipment-designer-preview .device-node [data-block="c:volume"][data-screen-color="blue"] .designed-led-ring'),null,{timeout:5000});
        assert.deepEqual((await draft()).lighting,{backlight:true,rings:['c:volume'],leds:{'c:volume':'blue'}});
        await page.keyboard.press('Escape');await settle();
        // Parts can still be selected, styled one by one and moved over the real finish.
        const onTop=await page.evaluate(()=>{const handle=document.querySelector('.designer-handle[data-block="c:sources.1"]'),r=handle.getBoundingClientRect();return document.elementFromPoint(r.left+r.width/2,r.top+r.height/2)?.closest('.designer-handle')===handle;});
        assert.equal(onTop,true,'handles sit above the finished unit');
        await handle('c:sources.1').click();await settle();
        await dialog.locator('.designer-option[data-field="part-style"][data-value="roundCap"]').click();
        await page.waitForFunction(()=>document.querySelector('.equipment-designer-preview .device-node [data-block="c:sources.1"] [data-design-button="roundCap"]'),null,{timeout:5000});
        assert.deepEqual((await draft()).styles,{'c:sources.1':'roundCap'},'one key takes its own style');
        assert.notEqual(await page.locator('.equipment-designer-preview .device-node [data-block="c:sources.0"] button').getAttribute('data-design-button'),'roundCap','the other keys keep the general style');
        const finishMove=await page.evaluate(()=>{
            const {draft}=__signal.designerState(),shape=EquipmentDesigner.layout(draft);
            for(const block of shape.blocks){
                const own={x:Math.round((block.x-shape.area.x)/shape.grid),y:Math.round((block.y-shape.area.y)/shape.grid)},map=EquipmentDesigner.freeCells(draft,block.key);
                for(let y=0;y<map.rows;y++)for(let x=0;x<map.columns;x++)if(map.mask[y*map.columns+x]&&Math.hypot(x-own.x,y-own.y)>2)return {key:block.key,cell:{x,y}};
            }
            return null;
        });
        assert(finishMove,'some part has free room');
        from=await centre(finishMove.key);to=await cellPoint(finishMove.key,finishMove.cell);
        await page.mouse.move(from.x,from.y);await page.mouse.down();await page.keyboard.down('Alt');await page.mouse.move(to.x,to.y,{steps:8});
        assert.equal(await page.locator('.designer-ghost.is-free').count(),1,'dragging works in the finish step');
        await page.mouse.up();await page.keyboard.up('Alt');await settle();
        assert.deepEqual((await draft()).layout[finishMove.key],finishMove.cell,'the part moves in the finish step');
        await assertNoOverlap('after a move in the finish step');
        await dialog.locator('[data-designer-view="blueprint"]').click();await settle();
        assert.equal(await page.locator('.equipment-designer-preview.is-blueprint').count(),1,'the blueprint can be viewed at any step');
        await dialog.locator('[data-designer-view="finish"]').click();

        // Escape with changes asks before discarding.
        await page.keyboard.press('Escape');
        await page.locator('#app-confirm-dialog').waitFor({state:'visible'});
        await page.locator('#app-confirm-dialog [data-dialog-cancel]').click();
        assert.equal(await dialog.isVisible(),true,'continuing keeps the work');
        assert.equal(await dialog.locator('[data-designer-save]').isDisabled(),false,await status.textContent());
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
                knob:pre.el.querySelector('[data-integrated-knob="volume"]').dataset.knobModel,connections:__signal.appState.project.connections.length,
                plate:pre.el.querySelector('.designed-block-nameplate')?.getAttribute('translate')};
        },id);
        assert.equal(placed.type,'preDisplay');
        assert.match(placed.label,/^Orbe Prisma P1/);
        assert.deepEqual([placed.width,placed.height],[760,150]);
        assert(placed.faceVisible&&placed.hiddenOriginal);
        assert.deepEqual(placed.ports.sort(),['line0L','line0R','line1L','line1R','preL','preR'].sort());
        assert.equal(placed.knob,'machined');
        assert.equal(placed.connections,2);
        assert.equal(placed.plate,'no','typed names are not translated');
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

        // Editing the model and saving offers to update the units already placed.
        await page.locator(`.catalog-item[data-template="design:${id}"] .designer-tile-edit`).click();
        await dialog.waitFor({state:'visible'});
        assert.equal(await dialog.locator('#equipment-designer-title').textContent(),'Editar Orbe Prisma P1');
        await dialog.locator('[data-designer-step="3"]').click();
        await dialog.locator('.designer-option[data-field="material"][data-value="graphite"]').click();
        await dialog.locator('[data-designer-save]').click();
        await page.locator('#app-confirm-dialog').waitFor({state:'visible'});
        assert.match(await page.locator('#app-confirm-message').textContent(),/1 aparelho deste modelo/);
        await page.locator('#app-confirm-dialog [data-dialog-accept]').click();
        await page.waitForFunction(()=>Object.values(__signal.appState.project.devices).some(dev=>dev.design?.material==='graphite'&&dev.el.dataset.designMaterial==='graphite'),null,{timeout:5000});
        assert.equal(await page.evaluate(()=>__signal.appState.project.connections.length),2,'connections survive the update');

        // Deleting asks first and leaves placed units working.
        await page.locator(`.catalog-item[data-template="design:${id}"] .designer-tile-edit`).click();
        await dialog.waitFor({state:'visible'});
        await dialog.locator('[data-designer-delete]').click();
        await page.locator('#app-confirm-dialog [data-dialog-accept]').click();
        await dialog.waitFor({state:'hidden'});
        assert.equal(await page.locator(`.catalog-item[data-template="design:${id}"]`).count(),0);
        assert.equal(await page.evaluate(()=>Object.values(__signal.appState.project.devices).some(dev=>dev.design)),true);
        // Specifications reach the simulation: power, minimum load and speaker impedance follow the design.
        const specs=await page.evaluate(()=>{
            const E=EquipmentDesigner;
            const amp=__signal.createDevice('integratedBlue',80,600,'spec-amp',false,{...E.defaults('integrated'),specs:{watts:200,minOhms:8,phonesVolts:4,phonesOhms:33}});
            const speaker=__signal.createDevice('spkPassiveWood',900,600,'spec-spk',false,{...E.defaults('speakerPassive'),specs:{ohms:4,speakerWatts:150,bass:3,mid:0,treble:1,cutoff:55}});
            __signal.selectDevice('spec-amp');
            const text=document.querySelector('.model-specs')?.textContent||'';
            return {watts:amp.state.ratedWatts,min:amp.state.minOhms,phones:amp.state.headphoneOutputOhms,ohms:speaker.state.speakerOhms,load:speaker.state.speakerWatts,shown:/200 W/.test(text)&&!/320 W/.test(text)};
        });
        assert.deepEqual(specs,{watts:200,min:8,phones:33,ohms:4,load:150,shown:true});
        // A valve character drives the sound model and warms up; a placed unit opens its spec sheet.
        const valve=await page.evaluate(()=>{
            const E=EquipmentDesigner,design=E.normalize({...E.defaults('power'),name:'Tube 40',specs:{character:'valve',watts:40,minOhms:4},tubes:true});
            const amp=__signal.createDevice('powerStereo',80,900,'valve-amp',false,design);
            return {drive:amp.amplificationProfile?.drive,warm:amp.valveWarmGains?.length>0,tubes:amp.el.querySelectorAll('.designed-tube').length};
        });
        assert.deepEqual(valve,{drive:.95,warm:true,tubes:4});
        await page.evaluate(()=>__signal.selectDevice('valve-amp'));
        await page.locator('#inspector-content [data-design-sheet]').click();
        const sheet=page.locator('.design-sheet-dialog');await sheet.waitFor({state:'visible'});
        assert.match(await sheet.locator('#design-sheet-title').textContent(),/Tube 40/);
        assert.match(await sheet.textContent(),/Valvulado/);
        assert.match(await sheet.textContent(),/40 W \/ 8 Ω · 64 W \/ 4 Ω/);
        assert.equal(await sheet.locator('.design-sheet-photo .designed-device').count(),1,'the sheet shows a picture of the unit');
        await sheet.locator('[data-sheet-close]').click();await sheet.waitFor({state:'hidden'});
        // New types keep the real unit's mechanism and controls: faders, reels, platter and the sub's crossover.
        const types=await page.evaluate(async()=>{
            const E=EquipmentDesigner,wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));
            const make=(base,id,x,y,patch={})=>__signal.createDevice(E.BASES[base].type,x,y,id,false,E.normalize({...E.defaults(base),...patch}));
            const eq=make('equalizer','d-eq',80,1200),tape=make('tape','d-tape',80,1500),tt=make('turntable','d-tt',900,1200),sub=make('subwoofer','d-sub',900,1500,{specs:{activeWatts:200,crossover:80}});
            const fader=eq.el.querySelector('.designed-face .designed-box .graphic-eq-fader[data-band="2"]');
            fader.value=fader.max;fader.dispatchEvent(new Event('input',{bubbles:true}));
            tape.audioBuffer=__signal.appState.audio.context?.createBuffer(2,8000,8000);tape.fileOffset=0;
            tape.el.querySelector('.designed-face [data-source-play]').click();
            tt.el.querySelector('.designed-face [data-tt="startstop"]').click();await wait(200);
            return {band:eq.state.eq[2],reels:tape.el.querySelectorAll('.designed-deck .tape-reel').length,tape:tape.state.playing,
                record:!!tt.el.querySelector('.designed-deck .at-deck .at-record'),spinning:tt.state.tt.running,
                woofers:sub.el.querySelectorAll('.designed-driver').length,sub:sub.state.activeWatts};
        });
        assert.deepEqual(types,{band:12,reels:2,tape:true,record:true,spinning:true,woofers:1,sub:200});
        assert.deepEqual(errors,[]);
        console.log('Equipment designer: workbench, blueprint, grid placement with pushing and limits, undo, finish, library, wiring, restore, update and deletion passed.');
    }finally{await browser.close();}
})().catch(error=>{console.error(error);process.exit(1);});
