/* Equipment designer: the "Meus equipamentos" catalogue group and the step editor with a live preview. */
        const DESIGN_BASE_NOTES={
            source:'Toca CDs e envia sinal de linha.',preamp:'Seleciona fontes e controla o volume antes da potência.',
            integrated:'Pré e potência no mesmo chassi; liga direto nas caixas passivas.',power:'Recebe sinal de linha e alimenta caixas passivas.',
            headphone:'Amplifica sinal de linha para fones.',speakerActive:'Caixa com amplificador interno; recebe sinal de linha.',
            speakerPassive:'Caixa sem amplificador; precisa de um amplificador.'
        };
        const DESIGN_STEPS=['Tipo','Dimensões','Controles e telas','Entradas e saídas','Acabamento'];
        // Until the finish step the preview is a blueprint: structure first, materials and styles last.
        const FINISH_STEP=DESIGN_STEPS.length-1;
        const designSection=document.createElement('section');designSection.className='mb-6 catalog-category designer-catalog';
        designSection.innerHTML='<h3 class="text-[10px] font-bold text-gray-400 mb-3 tracking-wider uppercase" aria-level="2">Meus equipamentos</h3><div class="grid grid-cols-2 gap-3"></div>';
        quickCatalog.after(designSection);
        const designGrid=designSection.querySelector('.grid');
        const designCreateTile=document.createElement('button');designCreateTile.type='button';designCreateTile.className='catalog-item designer-create-tile rounded-lg p-3 flex flex-col items-center justify-center gap-2';
        designCreateTile.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14"/></svg><span class="catalog-product-label text-xs text-center">Criar equipamento</span>';
        designCreateTile.addEventListener('click',()=>openEquipmentDesigner());
        const designIconFor=base=>catalogItems.find(item=>item.dataset.template===EquipmentDesigner.BASES[base].type)?.firstElementChild?.cloneNode(true)||document.createElement('div');
        function renderDesignCatalog(){
            const tiles=[...designLibrary.values()].map(design=>{
                const item=document.createElement('div');item.className='catalog-item designer-design-tile rounded-lg p-3 flex flex-col items-center justify-center gap-2';
                item.dataset.template='design:'+design.id;item.dataset.catalogCategory='Meus equipamentos';
                const label=document.createElement('span');label.className='catalog-product-label text-xs text-center';label.textContent=designDisplayName(design);
                const base=document.createElement('small');base.className='designer-tile-base';base.textContent=EquipmentDesigner.BASES[design.base].label;
                const edit=document.createElement('button');edit.type='button';edit.className='designer-tile-edit';
                edit.setAttribute('aria-label',`Editar ${designDisplayName(design)}`);edit.title='Editar equipamento';
                edit.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m4 20 1-4L16 5l3 3L8 19Z"/></svg>';
                edit.addEventListener('pointerdown',event=>event.stopPropagation());
                edit.addEventListener('click',event=>{event.stopPropagation();openEquipmentDesigner(design);});
                item.append(designIconFor(design.base),label,base,edit);bindCatalogItem(item);return item;
            });
            designGrid.replaceChildren(designCreateTile,...tiles);
            AudioSystemLanguage.translateTree?.(designSection);
            filterDesignCatalog();
        }
        // The group follows the catalogue's search; with a category picked it stays out of the way.
        function filterDesignCatalog(){
            const query=normalizeSearch(equipmentSearch.value),terms=query.split(/\s+/).filter(Boolean);
            let visible=0;
            designGrid.querySelectorAll('.designer-design-tile').forEach(item=>{
                const text=normalizeSearch(`${item.textContent} meus equipamentos personalizado`);
                item.hidden=!terms.every(term=>text.includes(term));if(!item.hidden)visible++;
            });
            designCreateTile.hidden=terms.length>0&&!['criar','equipamento','meus','personalizado'].some(word=>terms.some(term=>term.length>=3&&word.startsWith(term)));
            designSection.hidden=terms.length?visible===0&&designCreateTile.hidden:selectedSetupCategory!==null;
            if(terms.length&&visible)searchEmpty.hidden=true;
        }
        equipmentSearch.addEventListener('input',filterDesignCatalog);
        renderDesignCatalog();

        // Editor
        const designerDialog=document.createElement('dialog');designerDialog.className='app-confirm-dialog equipment-designer-dialog';
        designerDialog.setAttribute('aria-labelledby','equipment-designer-title');
        designerDialog.innerHTML=`<form method="dialog" class="equipment-designer-card">
            <header class="equipment-designer-header"><span class="app-confirm-kicker">Criar equipamento</span><h2 id="equipment-designer-title">Novo equipamento</h2>
                <ol class="equipment-designer-steps">${DESIGN_STEPS.map((step,index)=>`<li><button type="button" data-designer-step="${index}">${index+1}. <span>${step}</span></button></li>`).join('')}</ol></header>
            <div class="equipment-designer-body">
                <div class="equipment-designer-stage">
                    <div class="equipment-designer-preview equipment-preview-world" role="group" aria-label="Prévia do equipamento"></div>
                    <div class="designer-part-tools" data-designer-tools></div>
                </div>
                <div class="equipment-designer-form" data-designer-form></div>
            </div>
            <p class="equipment-designer-status" role="status" aria-live="polite" data-designer-status></p>
            <footer class="app-confirm-actions equipment-designer-actions">
                <button type="button" data-designer-delete class="is-danger" hidden>Excluir</button>
                <span class="equipment-designer-spacer"></span>
                <button type="button" data-designer-cancel>Cancelar</button>
                <button type="button" data-designer-back>Voltar</button>
                <button type="button" data-designer-next>Avançar</button>
                <button type="button" data-designer-save>Salvar</button>
            </footer></form>`;
        document.body.appendChild(designerDialog);
        const designerTools=designerDialog.querySelector('[data-designer-tools]'),designerForm=designerDialog.querySelector('[data-designer-form]'),designerPreview=designerDialog.querySelector('.equipment-designer-preview'),designerStatus=designerDialog.querySelector('[data-designer-status]');
        let designerDraft=null,designerStep=0,designerPreviewFrame=0,designerSelected=null,designerNotice='',designerFocusBlock=null;
        const escapeHtml=text=>String(text).replace(/[&<>"']/g,char=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'})[char]);
        const optionGroup=(label,field,options,current,disabled=new Set())=>`<fieldset class="designer-field"><legend>${label}</legend><div class="designer-options">${
            Object.entries(options).map(([value,text])=>`<button type="button" class="designer-option" data-field="${field}" data-value="${value}" aria-pressed="${String(String(current)===String(value))}"${disabled.has(String(value))?' disabled':''}>${escapeHtml(text)}</button>`).join('')}</div></fieldset>`;
        const checkGroup=(label,field,entries,chosen)=>`<fieldset class="designer-field"><legend>${label}</legend><div class="designer-checks">${
            Object.entries(entries).map(([key,item])=>`<label class="designer-check"><input type="checkbox" data-field="${field}" value="${key}"${chosen.includes(key)?' checked':''}${item.required?' disabled':''}><span>${escapeHtml(item.label)}${item.required?' <small>(obrigatório)</small>':''}</span></label>`).join('')}</div></fieldset>`;
        function renderDesignerStep(){
            const draft=designerDraft,spec=EquipmentDesigner.BASES[draft.base],speaker=spec.kind==='speaker';
            let html='';
            if(designerStep===0){
                html=`<fieldset class="designer-field"><legend>Tipo de equipamento</legend><div class="designer-bases">${Object.entries(EquipmentDesigner.BASES).map(([key,base])=>
                    `<button type="button" class="designer-base" data-field="base" data-value="${key}" aria-pressed="${String(draft.base===key)}"><strong>${escapeHtml(base.label)}</strong><span>${escapeHtml(DESIGN_BASE_NOTES[key])}</span></button>`).join('')}</div></fieldset>
                    <div class="designer-text-fields"><label>Nome do modelo<input type="text" data-field="name" maxlength="32" value="${escapeHtml(draft.name)}" autocomplete="off"></label>
                    <label>Marca (opcional)<input type="text" data-field="brand" maxlength="16" value="${escapeHtml(draft.brand)}" autocomplete="off"></label></div>`;
            }else if(designerStep===1){
                const fitting=new Set(EquipmentDesigner.fittingWidths(draft).map(String));
                const widths=Object.fromEntries(EquipmentDesigner.widthsFor(draft.base).map(width=>[width,`${width} mm`]));
                const heights=Object.fromEntries(EquipmentDesigner.heightsFor(draft.base).map(height=>[height,`${height} mm`]));
                html=optionGroup('Largura','width',widths,draft.width,new Set(Object.keys(widths).filter(width=>!fitting.has(width))))
                    +optionGroup('Altura','height',heights,draft.height);
            }else if(designerStep===2){
                if(Object.keys(spec.controls).length)html+=checkGroup('Controles','controls',spec.controls,draft.controls);
                if(speaker)html+=optionGroup('Alto-falantes','drivers',{1:'1 via',2:'2 vias',3:'3 vias'},draft.drivers);
                else{
                    const screens={...EquipmentDesigner.SCREEN_KINDS};if(!spec.readout)delete screens.readout;
                    html+=optionGroup('Tela','screen.kind',screens,draft.screen.kind);
                }
            }else if(designerStep===3){
                html=checkGroup('Entradas e saídas','ports',spec.ports,draft.ports)+'<p class="designer-hint">As conexões seguem as regras de sinal do tipo escolhido: os cabos aceitos são os mesmos de um aparelho de série. As teclas de entrada acompanham as entradas marcadas.</p>';
            }else{
                const materials=Object.fromEntries(Object.entries(EquipmentDesigner.materialsFor(draft.base)).map(([key,material])=>[key,material.label]));
                const fitted=draft.controls.map(key=>spec.controls[key]);
                html=optionGroup(speaker?'Gabinete':'Acabamento da frente','material',materials,draft.material);
                if(fitted.some(control=>control.knob))html+=optionGroup('Estilo dos knobs','knob',EquipmentDesigner.KNOB_STYLES,draft.knob);
                if(fitted.some(control=>control.button))html+=optionGroup('Estilo dos botões','button',EquipmentDesigner.BUTTON_STYLES,draft.button);
                if(speaker)html+=optionGroup('Tela frontal','grille',EquipmentDesigner.GRILLES,draft.grille);
                else{
                    html+=optionGroup('Chave de energia','power',EquipmentDesigner.POWER_STYLES,draft.power);
                    if(draft.screen.kind!=='none')html+=optionGroup('Cor da tela','screen.color',EquipmentDesigner.SCREEN_COLORS,draft.screen.color);
                }
            }
            designerForm.innerHTML=html;
            designerDialog.querySelectorAll('[data-designer-step]').forEach(button=>button.setAttribute('aria-current',String(Number(button.dataset.designerStep)===designerStep)));
            designerDialog.querySelector('[data-designer-back]').disabled=designerStep===0;
            designerDialog.querySelector('[data-designer-next]').hidden=designerStep===DESIGN_STEPS.length-1;
            AudioSystemLanguage.translateTree?.(designerDialog);
            updateDesignerStatus();
            if(designerPreview.classList.contains('is-blueprint')!==(designerStep<FINISH_STEP))scheduleDesignerPreview();
        }
        function updateDesignerStatus(){
            const errors=EquipmentDesigner.validate(designerDraft),shape=EquipmentDesigner.layout(designerDraft);
            designerStatus.textContent=errors[0]||designerNotice||`${designerDraft.width} × ${designerDraft.height} mm · ${shape.widthPx} × ${shape.heightPx} px no estúdio`;
            designerStatus.classList.toggle('is-error',errors.length>0||!!designerNotice);
            designerDialog.querySelector('[data-designer-save]').disabled=errors.length>0;
        }
        let designerScale=1;
        // A line drawing of the front, built from the same blocks the device uses, with its measurements.
        function designBlueprint(design,shape){
            const spec=EquipmentDesigner.BASES[design.base],make=(className,tag='div')=>{const node=document.createElement(tag);node.className=className;return node;};
            const box=(node,x,y,w,h)=>{Object.assign(node.style,{left:x+'px',top:y+'px',width:w+'px',height:h+'px'});return node;};
            const label=text=>{const node=make('blueprint-caption','span');node.textContent=text;return node;};
            const root=box(make('designer-blueprint'),0,0,shape.widthPx,shape.heightPx);root.setAttribute('aria-hidden','true');
            root.appendChild(box(make('blueprint-outline'),0,0,shape.widthPx,shape.heightPx));
            const measure=(axis,text)=>{const node=make('blueprint-measure blueprint-measure-'+axis);const value=make('blueprint-measure-value','span');value.textContent=text;node.appendChild(value);root.appendChild(node);};
            measure('x',`${design.width} mm`);measure('y',`${design.height} mm`);
            if(spec.kind==='speaker'){
                const plateTop=shape.panelTop-34,baffle=box(make('blueprint-baffle'),12,12,shape.widthPx-24,Math.max(40,plateTop-18));
                const ratio={full:.7,woofer:.66,mid:.44,tweeter:.22},kinds=design.drivers===1?['full']:design.drivers===2?['tweeter','woofer']:['tweeter','mid','woofer'];
                const limit=(Math.max(40,plateTop-18)-16)*.46;
                kinds.forEach(kind=>{const size=Math.min(shape.widthPx*ratio[kind],limit);const driver=make('blueprint-driver','span');Object.assign(driver.style,{width:size+'px',height:size+'px'});baffle.appendChild(driver);});
                root.append(baffle,box(make('blueprint-zone'),12,plateTop,shape.widthPx-24,28),box(make('blueprint-zone'),8,shape.panelTop,shape.widthPx-16,shape.heightPx-8-shape.panelTop));
            }
            for(const block of shape.blocks){
                const node=box(make('blueprint-block blueprint-block-'+block.kind),block.x,block.y,block.w,block.h);node.dataset.block=block.key;
                if(block.kind==='control'){
                    const control=spec.controls[block.control],row=make('blueprint-parts');
                    block.elements.forEach(()=>{const part=make(control.knob?'blueprint-knob':control.tray?'blueprint-tray':'blueprint-key','span');Object.assign(part.style,{width:block.part.w+'px',height:block.part.h+'px'});row.appendChild(part);});
                    node.append(row,label(control.short||control.label));
                }else if(block.kind==='port'){
                    const group=spec.ports[block.port],row=make('blueprint-parts blueprint-ports');
                    group.nodes.forEach(()=>row.appendChild(make(group.wide?'blueprint-socket is-wide':'blueprint-socket','span')));
                    node.append(row,label(group.short||group.label));
                }else if(block.kind==='power'){
                    const part=make('blueprint-key','span');Object.assign(part.style,{width:block.switch.w+'px',height:block.switch.h+'px'});node.appendChild(part);
                }else if(block.kind==='nameplate')node.append(label(design.brand||'Marca'),label(design.name));
                else if(block.kind==='screen')node.append(label(EquipmentDesigner.SCREEN_KINDS[design.screen.kind]));
                root.appendChild(node);
            }
            return root;
        }
        function renderDesignerPreview(){
            designerPreviewFrame=0;
            const preview=createDevice(EquipmentDesigner.BASES[designerDraft.base].type,0,0,null,true,designerDraft);
            if(!preview)return;
            const el=preview.el;el.classList.remove('catalog-placement-preview');el.querySelector('.catalog-placement-label')?.remove();
            el.hidden=false;el.style.left='50%';el.style.top='50%';el.style.position='absolute';
            const pad=designerStep<FINISH_STEP?96:32;// room for the blueprint's measurements
            designerScale=Math.max(.2,Math.min(1,(designerPreview.clientWidth-pad)/(el.offsetWidth||1),(designerPreview.clientHeight-pad)/(el.offsetHeight||1)));
            const transform=`translate(-50%,-50%) scale(${designerScale.toFixed(3)})`;el.style.transform=transform;
            // Handles sit over each part, in the device's own coordinates, so they can be moved on the grid.
            const shape=EquipmentDesigner.layout(designerDraft),overlay=document.createElement('div');overlay.className='designer-handles';
            Object.assign(overlay.style,{width:shape.widthPx+'px',height:shape.heightPx+'px',transform});
            const grid=document.createElement('div');grid.className='designer-grid';
            Object.assign(grid.style,{left:shape.area.x+'px',top:shape.area.y+'px',width:shape.area.w+'px',height:shape.area.h+'px',backgroundSize:`${shape.grid}px ${shape.grid}px`});
            overlay.appendChild(grid);
            for(const block of shape.blocks){
                const handle=document.createElement('button');handle.type='button';handle.className='designer-handle';handle.dataset.block=block.key;
                Object.assign(handle.style,{left:block.x+'px',top:block.y+'px',width:block.w+'px',height:block.h+'px'});
                handle.setAttribute('aria-label',`Mover ${block.label}`);handle.title=block.label;
                handle.setAttribute('aria-pressed',String(designerSelected===block.key));
                overlay.appendChild(handle);
            }
            const blueprint=designerStep<FINISH_STEP;
            designerPreview.classList.toggle('is-blueprint',blueprint);
            if(blueprint)overlay.prepend(designBlueprint(designerDraft,shape));
            designerPreview.replaceChildren(el,overlay);
            AudioSystemLanguage.translateTree?.(overlay);
            if(designerFocusBlock){overlay.querySelector(`.designer-handle[data-block="${CSS.escape(designerFocusBlock)}"]`)?.focus({preventScroll:true});designerFocusBlock=null;}
            if(designerSelected&&!shape.blocks.some(block=>block.key===designerSelected))designerSelected=null;
            // Leave the size slider alone while it is being dragged; it refreshes on release.
            if(!document.activeElement?.matches('[data-designer-size]'))renderDesignerTools(shape);
            updateDesignerStatus();
            designerPreview.setAttribute('aria-label',`Prévia: ${designDisplayName(designerDraft)}, ${designerDraft.width} × ${designerDraft.height} mm`);
        }
        // The selected part: its free size (knobs and keys) and a way back to the automatic position.
        function renderDesignerTools(shape=EquipmentDesigner.layout(designerDraft)){
            const block=shape.blocks.find(item=>item.key===designerSelected);
            const pinned=Object.keys(designerDraft.layout).length>0;
            let html='';
            if(block){
                html+=`<strong class="designer-part-name">${escapeHtml(block.label)}</strong>`;
                if(block.sizable){const value=designerDraft.sizes[block.control]||100;
                    html+=`<label class="designer-size">Tamanho<input type="range" data-designer-size="${block.control}" min="${EquipmentDesigner.SIZE_MIN}" max="${EquipmentDesigner.SIZE_MAX}" step="${EquipmentDesigner.SIZE_STEP}" value="${value}"><output>${value}%</output></label>`;}
                else html+='<span class="designer-hint">Conectores, telas e placa têm tamanho fixo.</span>';
                if(designerDraft.layout[block.key])html+='<button type="button" data-designer-unpin>Posição automática</button>';
            }else html+='<span class="designer-hint">Arraste as peças na prévia para posicioná-las na grade. Clique em uma peça para ajustar o tamanho; com o teclado, use Tab e as setas.</span>';
            if(pinned)html+='<button type="button" data-designer-reset>Reorganizar tudo</button>';
            designerTools.innerHTML=html;
            AudioSystemLanguage.translateTree?.(designerTools);
        }
        function noticeDesigner(message){designerNotice=message;updateDesignerStatus();clearTimeout(noticeDesigner.timer);noticeDesigner.timer=setTimeout(()=>{designerNotice='';updateDesignerStatus();},3200);}
        const designCell=(shape,block,x,y)=>({x:Math.round((x-shape.area.x)/shape.grid),y:Math.round((y-shape.area.y)/shape.grid)});
        function clearDesignerNotice(){clearTimeout(noticeDesigner.timer);designerNotice='';}
        function pinDesignBlock(key,cell){
            clearDesignerNotice();designerSelected=key;designerFocusBlock=key;
            changeDesign({layout:{...designerDraft.layout,[key]:cell}},false);
        }
        designerPreview.addEventListener('pointerdown',event=>{
            const handle=event.target.closest('.designer-handle');if(!handle||event.button!==0)return;
            event.preventDefault();handle.focus({preventScroll:true});handle.setPointerCapture(event.pointerId);
            const key=handle.dataset.block,shape=EquipmentDesigner.layout(designerDraft),block=shape.blocks.find(item=>item.key===key);
            const parts=designerPreview.querySelectorAll(`.device-node [data-block="${CSS.escape(key)}"],.designer-blueprint [data-block="${CSS.escape(key)}"]`);
            const start={x:event.clientX,y:event.clientY};let cell=null,moved=false,valid=true;
            designerPreview.classList.add('is-arranging');handle.classList.add('is-dragging');
            const move=ev=>{
                const dx=(ev.clientX-start.x)/designerScale,dy=(ev.clientY-start.y)/designerScale;
                if(!moved&&Math.hypot(dx,dy)<3)return;moved=true;
                cell=designCell(shape,block,block.x+dx,block.y+dy);
                const x=shape.area.x+cell.x*shape.grid,y=shape.area.y+cell.y*shape.grid;
                valid=EquipmentDesigner.canPlace(designerDraft,key,cell);
                for(const node of [handle,...parts]){node.style.left=x+'px';node.style.top=y+'px';}
                handle.classList.toggle('is-invalid',!valid);
            };
            const up=ev=>{
                handle.removeEventListener('pointermove',move);handle.removeEventListener('pointerup',up);handle.removeEventListener('pointercancel',up);
                designerPreview.classList.remove('is-arranging');
                if(!moved){designerSelected=designerSelected===key?null:key;designerFocusBlock=key;renderDesignerPreview();return;}
                if(ev.type==='pointerup'&&valid&&cell){pinDesignBlock(key,cell);return;}
                if(!valid)noticeDesigner('Esse lugar está ocupado ou fora da frente. As peças não podem se sobrepor.');
                designerFocusBlock=key;renderDesignerPreview();
            };
            handle.addEventListener('pointermove',move);handle.addEventListener('pointerup',up);handle.addEventListener('pointercancel',up);
        });
        // Arrow keys move the focused part one grid cell, skipping over occupied cells.
        designerPreview.addEventListener('keydown',event=>{
            const handle=event.target.closest('.designer-handle');if(!handle)return;
            const step={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[event.key];if(!step)return;
            event.preventDefault();
            const key=handle.dataset.block,shape=EquipmentDesigner.layout(designerDraft),block=shape.blocks.find(item=>item.key===key);
            const origin=designCell(shape,block,block.x,block.y),distance=event.shiftKey?4:1;
            for(let n=distance;n<=distance+80;n++){
                const cell={x:origin.x+step[0]*n,y:origin.y+step[1]*n};
                if(cell.x<0||cell.y<0||shape.area.x+cell.x*shape.grid+block.w>shape.area.x+shape.area.w+shape.grid||shape.area.y+cell.y*shape.grid+block.h>shape.area.y+shape.area.h+shape.grid)break;
                if(EquipmentDesigner.canPlace(designerDraft,key,cell)){pinDesignBlock(key,cell);return;}
            }
            noticeDesigner('Não há espaço livre nessa direção.');
        });
        designerTools.addEventListener('input',event=>{
            const range=event.target.closest('input[data-designer-size]');if(!range)return;
            const key=range.dataset.designerSize,value=Number(range.value);
            const next=EquipmentDesigner.normalize({...designerDraft,sizes:{...designerDraft.sizes,[key]:value}});
            if(!EquipmentDesigner.layout(next).fits){range.value=String(designerDraft.sizes[key]||100);noticeDesigner('Não há espaço na frente para esta peça maior. Libere espaço ou aumente a frente.');return;}
            range.nextElementSibling.textContent=value+'%';clearDesignerNotice();
            designerDraft=next;scheduleDesignerPreview();updateDesignerStatus();
        });
        designerTools.addEventListener('change',event=>{if(event.target.closest('input[data-designer-size]'))renderDesignerTools();});
        designerTools.addEventListener('click',event=>{
            if(event.target.closest('[data-designer-unpin]')){const layout={...designerDraft.layout};delete layout[designerSelected];designerFocusBlock=designerSelected;changeDesign({layout},false);}
            else if(event.target.closest('[data-designer-reset]')){designerSelected=null;changeDesign({layout:{}},false);}
        });
        const scheduleDesignerPreview=()=>{if(!designerPreviewFrame)designerPreviewFrame=requestAnimationFrame(renderDesignerPreview);};
        // A change that no longer fits widens the front to the narrowest width that does.
        function changeDesign(patch,rerender=true){
            const previous=designerDraft;
            designerDraft=EquipmentDesigner.normalize({...previous,...patch,id:previous.id});
            if(!EquipmentDesigner.layout(designerDraft).fits){const width=EquipmentDesigner.fittingWidths(designerDraft).find(value=>value>=designerDraft.width);if(width)designerDraft.width=width;}
            if(rerender)renderDesignerStep();else updateDesignerStatus();
            scheduleDesignerPreview();
        }
        designerForm.addEventListener('click',event=>{
            const option=event.target.closest('button[data-field]');if(!option||option.disabled)return;
            const field=option.dataset.field,value=option.dataset.value;
            if(field==='base'){if(value===designerDraft.base)return;const next=EquipmentDesigner.defaults(value);next.brand=designerDraft.brand;designerDraft=EquipmentDesigner.normalize({...next,id:designerDraft.id});renderDesignerStep();scheduleDesignerPreview();return;}
            if(field.startsWith('screen.'))changeDesign({screen:{...designerDraft.screen,[field.slice(7)]:value}});
            else changeDesign({[field]:['width','height','drivers'].includes(field)?Number(value):value});
        });
        designerForm.addEventListener('change',event=>{
            const input=event.target.closest('input[type="checkbox"][data-field]');if(!input)return;
            const field=input.dataset.field,chosen=[...designerForm.querySelectorAll(`input[data-field="${field}"]:checked`)].map(box=>box.value);
            changeDesign({[field]:chosen});
        });
        designerForm.addEventListener('input',event=>{
            const input=event.target.closest('input[type="text"][data-field]');if(!input)return;
            changeDesign({[input.dataset.field]:input.value},false);
        });
        designerDialog.querySelectorAll('[data-designer-step]').forEach(button=>button.addEventListener('click',()=>{designerStep=Number(button.dataset.designerStep);renderDesignerStep();}));
        designerDialog.querySelector('[data-designer-back]').addEventListener('click',()=>{designerStep=Math.max(0,designerStep-1);renderDesignerStep();});
        designerDialog.querySelector('[data-designer-next]').addEventListener('click',()=>{designerStep=Math.min(DESIGN_STEPS.length-1,designerStep+1);renderDesignerStep();});
        designerDialog.querySelector('[data-designer-cancel]').addEventListener('click',()=>designerDialog.close());
        designerDialog.addEventListener('close',()=>{cancelAnimationFrame(designerPreviewFrame);designerPreviewFrame=0;designerPreview.replaceChildren();});
        designerDialog.querySelector('[data-designer-save]').addEventListener('click',()=>{
            if(EquipmentDesigner.validate(designerDraft).length)return;
            const isNew=!designerDraft.id||!designLibrary.has(designerDraft.id);
            if(isNew&&designLibrary.size>=EquipmentDesigner.LIBRARY_LIMIT){designerStatus.textContent=`A biblioteca guarda até ${EquipmentDesigner.LIBRARY_LIMIT} equipamentos. Exclua um para criar outro.`;designerStatus.classList.add('is-error');return;}
            const design=EquipmentDesigner.normalize({...designerDraft,id:designerDraft.id||EquipmentDesigner.newId()});
            designLibrary.set(design.id,design);
            if(!EquipmentDesigner.writeLibrary(designStorage,[...designLibrary.values()])){designerStatus.textContent='Não foi possível salvar a biblioteca neste navegador. O modelo fica disponível até fechar a página.';designerStatus.classList.add('is-error');}
            designerDialog.close();
            if(selectedSetupCategory!==null)selectSetupCategory(null);
            renderDesignCatalog();
            const tile=designGrid.querySelector(`[data-template="design:${design.id}"]`);tile?.scrollIntoView({block:'nearest',inline:'nearest'});
            tile?.classList.add('is-new');setTimeout(()=>tile?.classList.remove('is-new'),1600);
        });
        designerDialog.querySelector('[data-designer-delete]').addEventListener('click',async()=>{
            const design=designLibrary.get(designerDraft.id);if(!design)return;
            const accepted=await showAppDialog({title:`Excluir ${designDisplayName(design)}?`,message:'O modelo sai da biblioteca. Aparelhos já colocados em projetos continuam funcionando.',acceptLabel:'Excluir',requireChoice:true});
            if(!accepted)return;
            designLibrary.delete(design.id);EquipmentDesigner.writeLibrary(designStorage,[...designLibrary.values()]);
            designerDialog.close();renderDesignCatalog();
        });
        function openEquipmentDesigner(design=null){
            designerDraft=EquipmentDesigner.normalize(design||EquipmentDesigner.defaults('integrated'));
            designerStep=design?1:0;designerSelected=null;designerNotice='';
            designerDialog.querySelector('#equipment-designer-title').textContent=design?`Editar ${designDisplayName(design)}`:'Novo equipamento';
            designerDialog.querySelector('[data-designer-delete]').hidden=!design;
            renderDesignerStep();
            designerDialog.showModal();
            renderDesignerPreview();
            designerDialog.querySelector('[data-designer-step="'+designerStep+'"]').focus();
        }
