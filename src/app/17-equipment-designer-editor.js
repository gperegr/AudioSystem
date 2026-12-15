/* Equipment designer: the "Meus equipamentos" catalogue group and the step editor with a live preview. */
        const DESIGN_BASE_NOTES={
            source:'Toca CDs e envia sinal de linha.',preamp:'Seleciona fontes e controla o volume antes da potência.',
            integrated:'Pré e potência no mesmo chassi; liga direto nas caixas passivas.',power:'Recebe sinal de linha e alimenta caixas passivas.',
            headphone:'Amplifica sinal de linha para fones.',speakerActive:'Caixa com amplificador interno; recebe sinal de linha.',
            speakerPassive:'Caixa sem amplificador; precisa de um amplificador.'
        };
        const DESIGN_STEPS=['Tipo','Dimensões e acabamento','Controles e telas','Entradas e saídas'];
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
                <div class="equipment-designer-preview equipment-preview-world" aria-label="Prévia do equipamento" role="img"></div>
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
        const designerForm=designerDialog.querySelector('[data-designer-form]'),designerPreview=designerDialog.querySelector('.equipment-designer-preview'),designerStatus=designerDialog.querySelector('[data-designer-status]');
        let designerDraft=null,designerStep=0,designerPreviewFrame=0,designerOverflow=false;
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
                const materials=Object.fromEntries(Object.entries(EquipmentDesigner.materialsFor(draft.base)).map(([key,material])=>[key,material.label]));
                html=optionGroup('Largura','width',widths,draft.width,new Set(Object.keys(widths).filter(width=>!fitting.has(width))))
                    +optionGroup('Altura','height',heights,draft.height)+optionGroup(speaker?'Gabinete':'Acabamento da frente','material',materials,draft.material);
            }else if(designerStep===2){
                if(Object.keys(spec.controls).length)html+=checkGroup('Controles','controls',spec.controls,draft.controls);
                if(Object.values(spec.controls).some(control=>control.knob))html+=optionGroup('Estilo dos knobs','knob',EquipmentDesigner.KNOB_STYLES,draft.knob);
                if(Object.values(spec.controls).some(control=>control.button))html+=optionGroup('Estilo dos botões','button',EquipmentDesigner.BUTTON_STYLES,draft.button);
                if(speaker){
                    html+=optionGroup('Alto-falantes','drivers',{1:'1 via',2:'2 vias',3:'3 vias'},draft.drivers)+optionGroup('Tela frontal','grille',EquipmentDesigner.GRILLES,draft.grille);
                }else{
                    html+=optionGroup('Chave de energia','power',EquipmentDesigner.POWER_STYLES,draft.power);
                    const screens={...EquipmentDesigner.SCREEN_KINDS};if(!spec.readout)delete screens.readout;
                    html+=optionGroup('Tela','screen.kind',screens,draft.screen.kind);
                    if(draft.screen.kind!=='none')html+=optionGroup('Cor da tela','screen.color',EquipmentDesigner.SCREEN_COLORS,draft.screen.color);
                }
            }else{
                html=checkGroup('Entradas e saídas','ports',spec.ports,draft.ports)+'<p class="designer-hint">As conexões seguem as regras de sinal do tipo escolhido: os cabos aceitos são os mesmos de um aparelho de série.</p>';
            }
            designerForm.innerHTML=html;
            designerDialog.querySelectorAll('[data-designer-step]').forEach(button=>button.setAttribute('aria-current',String(Number(button.dataset.designerStep)===designerStep)));
            designerDialog.querySelector('[data-designer-back]').disabled=designerStep===0;
            designerDialog.querySelector('[data-designer-next]').hidden=designerStep===DESIGN_STEPS.length-1;
            AudioSystemLanguage.translateTree?.(designerDialog);
            updateDesignerStatus();
        }
        function updateDesignerStatus(){
            const errors=EquipmentDesigner.validate(designerDraft),shape=EquipmentDesigner.layout(designerDraft);
            if(designerOverflow&&!errors.length)errors.push('Os controles e conexões escolhidos não cabem nesta largura. Escolha uma frente mais larga, mais alta ou menos peças.');
            designerStatus.textContent=errors[0]||`${designerDraft.width} × ${designerDraft.height} mm · ${shape.widthPx} × ${shape.heightPx} px no estúdio`;
            designerStatus.classList.toggle('is-error',errors.length>0);
            designerDialog.querySelector('[data-designer-save]').disabled=errors.length>0;
        }
        function renderDesignerPreview(){
            designerPreviewFrame=0;
            const preview=createDevice(EquipmentDesigner.BASES[designerDraft.base].type,0,0,null,true,designerDraft);
            if(!preview)return;
            const el=preview.el;el.classList.remove('catalog-placement-preview');el.querySelector('.catalog-placement-label')?.remove();
            el.hidden=false;el.style.left='50%';el.style.top='50%';el.style.position='absolute';
            designerPreview.replaceChildren(el);
            const scale=Math.min(1,(designerPreview.clientWidth-32)/(el.offsetWidth||1),(designerPreview.clientHeight-32)/(el.offsetHeight||1));
            el.style.transform=`translate(-50%,-50%) scale(${Math.max(.2,scale).toFixed(3)})`;
            // The estimate decides which sizes are offered; the rendered front has the last word.
            designerOverflow=[...el.querySelectorAll('.designed-row,.designed-controls,.designed-ports,.designed-panel')].some(node=>node.scrollWidth>node.clientWidth+6);
            updateDesignerStatus();
            designerPreview.setAttribute('aria-label',`Prévia: ${designDisplayName(designerDraft)}, ${designerDraft.width} × ${designerDraft.height} mm`);
        }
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
            designerStep=design?1:0;
            designerDialog.querySelector('#equipment-designer-title').textContent=design?`Editar ${designDisplayName(design)}`:'Novo equipamento';
            designerDialog.querySelector('[data-designer-delete]').hidden=!design;
            renderDesignerStep();
            designerDialog.showModal();
            renderDesignerPreview();
            designerDialog.querySelector('[data-designer-step="'+designerStep+'"]').focus();
        }
