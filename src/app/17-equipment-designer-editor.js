/* Equipment designer: the "Meus equipamentos" catalogue group and the full-screen workbench editor. */
        const DESIGN_BASE_NOTES={
            source:'Toca CDs e envia sinal de linha.',preamp:'Seleciona fontes e controla o volume antes da potência.',
            integrated:'Pré e potência no mesmo chassi; liga direto nas caixas passivas.',power:'Recebe sinal de linha e alimenta caixas passivas.',
            headphone:'Amplifica sinal de linha para fones.',speakerActive:'Caixa com amplificador interno; recebe sinal de linha.',
            speakerPassive:'Caixa sem amplificador; precisa de um amplificador.',
            equalizer:'Sete bandas de ajuste entre a fonte e o amplificador.',tape:'Rolos de fita aparentes, transporte e saída de linha.',
            turntable:'Prato, braço e tampa, com controles e saída RCA.',subwoofer:'Um woofer grande com amplificador e corte de graves.'
        };
        // Base (type, name and size), then the front is built on a blueprint, then the specifications are
        // set, and the finish is chosen last. Parts can be moved and resized while building and finishing.
        const DESIGN_PHASES=['Base','Montar a frente','Especificações','Acabamento'],BUILD_PHASE=1,SPECS_PHASE=2,FINISH_PHASE=3;
        const designerArranging=()=>designerPhase===BUILD_PHASE||designerPhase===FINISH_PHASE;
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


        // Workbench: a full-screen editor with the parts list, a zoomable canvas and an inspector.
        const designerDialog=document.createElement('dialog');designerDialog.className='app-confirm-dialog equipment-designer-dialog';
        designerDialog.setAttribute('aria-labelledby','equipment-designer-title');
        const designerIcon=path=>`<svg viewBox="0 0 24 24" aria-hidden="true"><path d="${path}"/></svg>`;
        designerDialog.innerHTML=`<form method="dialog" class="equipment-designer-card">
            <header class="designer-topbar">
                <button type="button" class="designer-icon-button" data-designer-close aria-label="Fechar" title="Fechar">${designerIcon('M6 6l12 12M18 6 6 18')}</button>
                <div class="designer-identity"><span class="app-confirm-kicker">Criar equipamento</span><h2 id="equipment-designer-title">Novo equipamento</h2><small data-designer-summary></small></div>
                <ol class="equipment-designer-steps">${DESIGN_PHASES.map((phase,index)=>`<li><button type="button" data-designer-step="${index}"><b>${index+1}</b> <span>${phase}</span></button></li>`).join('')}</ol>
                <span class="equipment-designer-spacer"></span>
                <div class="designer-topbar-actions">
                    <button type="button" data-designer-sheet>Ficha técnica</button>
                    <button type="button" data-designer-duplicate hidden>Duplicar</button>
                    <button type="button" data-designer-delete class="is-danger" hidden>Excluir</button>
                    <button type="button" data-designer-cancel>Cancelar</button>
                    <button type="button" data-designer-back>Voltar</button>
                    <button type="button" data-designer-next class="is-primary">Avançar</button>
                    <button type="button" data-designer-save class="is-primary">Salvar</button>
                </div>
            </header>
            <div class="designer-workbench">
                <aside class="designer-parts" data-designer-parts aria-label="Peças"></aside>
                <section class="designer-stage" aria-label="Canvas">
                    <div class="designer-view-switch" role="group" aria-label="Visualização">
                        <button type="button" data-designer-view="blueprint">Planta</button><button type="button" data-designer-view="finish">Acabamento</button>
                    </div>
                    <div class="equipment-designer-preview equipment-preview-world" role="group" aria-label="Prévia do equipamento"><div class="designer-sheet"><div class="designer-frame"><div class="designer-sheet-inner"></div></div></div></div>
                    <div class="designer-canvas-tools designer-canvas-history">
                        <button type="button" data-designer-undo aria-label="Desfazer" title="Desfazer (Ctrl+Z)">${designerIcon('M9 14 4 9l5-5M4 9h10a6 6 0 0 1 0 12h-3')}</button>
                        <button type="button" data-designer-redo aria-label="Refazer" title="Refazer (Ctrl+Shift+Z)">${designerIcon('m15 14 5-5-5-5M20 9H10a6 6 0 0 0 0 12h3')}</button>
                        <button type="button" data-designer-arrange>Auto-organizar</button>
                    </div>
                    <div class="designer-canvas-tools designer-canvas-zoom">
                        <button type="button" data-designer-zoom="-1" aria-label="Diminuir zoom" title="Diminuir zoom">${designerIcon('M5 12h14')}</button>
                        <button type="button" data-designer-zoom="0" title="Ajustar à tela">Ajustar</button>
                        <button type="button" data-designer-zoom="1" aria-label="Aumentar zoom" title="Aumentar zoom">${designerIcon('M12 5v14M5 12h14')}</button>
                    </div>
                </section>
                <aside class="designer-inspector equipment-designer-form" data-designer-form aria-label="Propriedades"></aside>
            </div>
            <footer class="designer-statusbar"><p class="equipment-designer-status" role="status" aria-live="polite" data-designer-status></p><span class="designer-shortcuts">Ctrl+Z desfaz · Del remove · setas movem · Shift+setas movem mais · Alt solta sem guias</span></footer>
        </form>`;
        document.body.appendChild(designerDialog);
        const $designer=selector=>designerDialog.querySelector(selector);
        const designerParts=$designer('[data-designer-parts]'),designerForm=$designer('[data-designer-form]'),designerPreview=$designer('.equipment-designer-preview');
        const designerSheet=$designer('.designer-sheet'),designerFrame=$designer('.designer-frame'),designerInner=$designer('.designer-sheet-inner'),designerStatus=$designer('[data-designer-status]');
        let designerDraft=null,designerInitial='',designerPhase=0,designerView=null,designerSelected=null,designerZoom=1,designerScale=1,designerPreviewFrame=0;
        let designerHistory=[],designerFuture=[],designerNotice=null,designerFocusBlock=null,designerTyping=false,designerDrag=null;
        const escapeHtml=text=>String(text).replace(/[&<>"']/g,char=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'})[char]);
        const designerSpec=()=>EquipmentDesigner.BASES[designerDraft.base];
        const designerShape=()=>EquipmentDesigner.layout(designerDraft);
        const designerFrozen=()=>Object.keys(designerDraft.layout).length>0;
        // Selection: a part ("c:…", "p:…", "power"…) or a decoration item ("d:<id>").
        const designerDecorOf=key=>key?.startsWith('d:')?designerDraft.decor.find(item=>item.id===key.slice(2)):null;
        const designerHas=key=>key.startsWith('d:')?!!designerDecorOf(key):designerShape().blocks.some(block=>block.key===key);
        const designerViewMode=()=>designerView||(designerPhase===FINISH_PHASE?'finish':'blueprint');
        const optionGroup=(label,field,options,current,{disabled=new Map(),thumb=null,className=''}={})=>`<fieldset class="designer-field"><legend>${label}</legend><div class="designer-options ${className}">${
            (Array.isArray(options)?options:Object.entries(options)).map(([value,text])=>{const reason=disabled.get(String(value));return `<button type="button" class="designer-option" data-field="${field}" data-value="${value}" aria-pressed="${String(String(current)===String(value))}"${reason?` disabled title="${escapeHtml(reason)}"`:''}>${thumb?thumb(value):''}<span>${escapeHtml(text)}</span></button>`;}).join('')}</div></fieldset>`;

        // History: every committed change can be undone; typing a name counts once per field visit.
        function designerCommit(next,{rerender=true}={}){
            designerHistory.push(JSON.stringify(designerDraft));if(designerHistory.length>80)designerHistory.shift();
            designerFuture=[];designerDraft=EquipmentDesigner.normalize({...next,id:designerDraft.id});
            if(designerSelected&&!designerHas(designerSelected))designerSelected=null;
            if(rerender)renderDesignerPanels();else updateDesignerChrome();
            scheduleDesignerPreview();
        }
        function designerTravel(from,to){
            if(!from.length)return;
            to.push(JSON.stringify(designerDraft));designerDraft=EquipmentDesigner.normalize(JSON.parse(from.pop()));
            if(designerSelected&&!designerHas(designerSelected))designerSelected=null;
            designerNotice=null;renderDesignerPanels();scheduleDesignerPreview();
        }
        function noticeDesigner(text,kind='info'){
            designerNotice={text,kind};updateDesignerChrome();
            clearTimeout(noticeDesigner.timer);noticeDesigner.timer=setTimeout(()=>{designerNotice=null;if(designerDraft)updateDesignerChrome();},4200);
        }
        // A change that no longer fits tries the next width that does, and says so; otherwise it is refused.
        function designerApply(patch,{refusal='Não há espaço na frente para isso. Aumente a frente ou remova outra peça.'}={}){
            let next=EquipmentDesigner.normalize({...designerDraft,...patch,id:designerDraft.id});
            if(!EquipmentDesigner.layout(next).fits){
                const width=EquipmentDesigner.fittingWidths(next).find(value=>value>=next.width);
                if(!width){noticeDesigner(refusal,'error');return false;}
                next={...next,width};noticeDesigner(`A frente passou para ${width} mm de largura para caber tudo.`);
            }
            designerCommit(next);return true;
        }

        // Inspector and parts list, by phase.
        function renderDesignerPanels(){
            const draft=designerDraft,spec=designerSpec(),speaker=spec.kind==='speaker',shape=designerShape();
            designerDialog.dataset.phase=String(designerPhase);
            designerParts.hidden=designerPhase!==BUILD_PHASE;
            if(designerPhase===BUILD_PHASE)renderDesignerParts(shape);
            let html='';
            if(designerPhase===0){
                html=`<fieldset class="designer-field"><legend>Tipo de equipamento</legend><div class="designer-bases">${Object.entries(EquipmentDesigner.BASES).map(([key,base])=>
                    `<button type="button" class="designer-base" data-field="base" data-value="${key}" aria-pressed="${String(draft.base===key)}"><strong>${escapeHtml(base.label)}</strong><span>${escapeHtml(DESIGN_BASE_NOTES[key])}</span></button>`).join('')}</div>
                    <p class="designer-hint">Trocar o tipo recomeça as peças e a montagem; o nome e a marca ficam.</p></fieldset>
                    <div class="designer-text-fields"><label>Nome do modelo<input type="text" data-field="name" maxlength="32" value="${escapeHtml(draft.name)}" autocomplete="off"></label>
                    <label>Marca (opcional)<input type="text" data-field="brand" maxlength="16" value="${escapeHtml(draft.brand)}" autocomplete="off"></label></div>`+designerSizeFields(draft);
            }else if(designerPhase===BUILD_PHASE){
                const block=shape.blocks.find(item=>item.key===designerSelected),decor=designerDecorOf(designerSelected);
                html=decor?designerDecorInspector(decor):block?designerPartInspector(block,shape):`<div class="designer-inspector-intro"><h3>Equipamento</h3><p class="designer-hint">Arraste as peças no canvas para posicioná-las. Clique em uma peça para mudar o tamanho, alinhar ou remover. Adicione peças pela lista.</p></div>`
                    +designerSizeFields(draft)+(speaker&&!spec.drivers?optionGroup('Alto-falantes','drivers',{1:'1 via',2:'2 vias',3:'3 vias'},draft.drivers):'');
            }else if(designerPhase===SPECS_PHASE)html=designerSpecsInspector(draft);
            else{
                const block=shape.blocks.find(item=>item.key===designerSelected),decor=designerDecorOf(designerSelected);
                if(decor)html=designerDecorInspector(decor);
                else if(block)html=designerFinishPartInspector(block);
                else{
                    const materials=Object.fromEntries(Object.entries(EquipmentDesigner.materialsFor(draft.base)).map(([key,material])=>[key,material.label]));
                    const fitted=draft.controls.map(key=>spec.controls[key]);
                    html=`<p class="designer-hint">Escolha o acabamento geral. Clique em uma peça no canvas para dar a ela um estilo próprio, mudar o tamanho ou movê-la.</p>`;
                    html+=optionGroup(speaker?'Gabinete':'Acabamento da frente','material',materials,draft.material,{thumb:value=>`<i class="designer-swatch" data-material="${value}"></i>`,className:'is-swatches'});
                    if(fitted.some(control=>control.knob))html+=optionGroup('Estilo dos knobs','knob',EquipmentDesigner.KNOB_STYLES,draft.knob,{thumb:knobThumb,className:'is-thumbs'});
                    if(fitted.some(control=>control.button))html+=optionGroup('Estilo dos botões','button',EquipmentDesigner.BUTTON_STYLES,draft.button,{thumb:buttonThumb,className:'is-thumbs'});
                    if(speaker)html+=optionGroup('Tela frontal','grille',EquipmentDesigner.GRILLES,draft.grille,{thumb:value=>`<i class="designer-swatch" data-grille="${value}"></i>`,className:'is-swatches'});
                    else{
                        html+=optionGroup('Chave de energia','power',EquipmentDesigner.POWER_STYLES,draft.power,{thumb:powerThumb,className:'is-thumbs'});
                        if(draft.screen.kind!=='none')html+=optionGroup('Cor da tela','screen.color',EquipmentDesigner.SCREEN_COLORS,draft.screen.color,{thumb:value=>`<i class="designer-dot" data-screen-color="${value}"></i>`,className:'is-swatches'});
                    }
                    html+=designerLogoFields(draft)+designerColorFields(draft,fitted.some(control=>control.knob))+designerDetailFields(draft,speaker);
                }
            }
            designerForm.innerHTML=html;
            AudioSystemLanguage.translateTree?.(designerForm);
            updateDesignerChrome();
        }
        // Sizes a front cannot hold are unavailable, with the reason beside them.
        function designerSizeFields(draft){
            const reason='Não cabe com as peças atuais. Remova peças ou aumente a outra medida.';
            const blocked=(field,values)=>new Map(values.filter(value=>!EquipmentDesigner.layout({...draft,[field]:value}).fits).map(value=>[String(value),reason]));
            const widths=EquipmentDesigner.widthsFor(draft.base),heights=EquipmentDesigner.heightsFor(draft.base);
            const noWidth=blocked('width',widths),noHeight=blocked('height',heights);
            return optionGroup('Largura','width',Object.fromEntries(widths.map(value=>[value,`${value} mm`])),draft.width,{disabled:noWidth,className:'is-compact'})
                +optionGroup('Altura','height',Object.fromEntries(heights.map(value=>[value,`${value} mm`])),draft.height,{disabled:noHeight,className:'is-compact'})
                +(noWidth.size||noHeight.size?`<p class="designer-hint">Medidas apagadas não comportam as peças escolhidas.</p>`:'');
        }
        const knobThumb=value=>`<i class="designer-knob-thumb" data-knob-style="${value}"></i>`;
        const buttonThumb=value=>`<i class="designer-key-thumb" data-button-style="${value}"></i>`;
        const powerThumb=value=>`<i class="designer-power-thumb" data-power-style="${value}"></i>`;
        const designerScreenKinds=()=>{const screens={...EquipmentDesigner.SCREEN_KINDS};delete screens.none;if(!designerSpec().readout)delete screens.readout;return screens;};
        function designerSizeControl(block){
            if(!block.sizable)return '<p class="designer-hint">Esta peça tem tamanho fixo.</p>';
            const value=designerDraft.sizes[block.key]||100;
            return `<label class="designer-size">Tamanho <output>${value}%</output><input type="range" data-designer-size="${escapeHtml(block.key)}" min="${EquipmentDesigner.SIZE_MIN}" max="${EquipmentDesigner.SIZE_MAX}" step="${EquipmentDesigner.SIZE_STEP}" value="${value}"></label><p class="designer-hint">Também pela alça no canto da peça.</p>`;
        }
        const designerAlignControl=()=>`<fieldset class="designer-field"><legend>Alinhar na frente</legend><div class="designer-align">${[['left','Esquerda'],['center','Centro'],['right','Direita'],['top','Topo'],['middle','Meio'],['bottom','Base']].map(([key,label])=>`<button type="button" data-designer-align="${key}">${label}</button>`).join('')}</div></fieldset>`;
        // Renaming a key, knob or socket: the legend on the front (and on a key that shows its own).
        const designerCaptionField=block=>block.kind==='control'||block.kind==='port'?`<label class="designer-caption-field">Legenda<input type="text" data-designer-caption="${escapeHtml(block.key)}" maxlength="${EquipmentDesigner.CAPTION_MAX}" value="${escapeHtml(block.caption)}" placeholder="${escapeHtml(block.natural)}" autocomplete="off" spellcheck="false" translate="no"></label><p class="designer-hint">Até ${EquipmentDesigner.CAPTION_MAX} letras. Apague para voltar a “${escapeHtml(block.natural)}”.</p>`:'';
        const designerLogoFields=draft=>optionGroup('Fonte da marca','logo.font',EquipmentDesigner.LOGO_FONTS,draft.logo.font,{thumb:value=>`<i class="designer-logo-thumb" data-logo-font="${value}">Aa</i>`,className:'is-thumbs'})
            +optionGroup('Aplicação da marca','logo.style',EquipmentDesigner.LOGO_STYLES,draft.logo.style,{thumb:value=>`<i class="designer-logo-thumb" data-logo-style="${value}">A</i>`,className:'is-thumbs'});
        // Colours from curated palettes; empty keeps what the finish brings.
        const colorThumb=palette=>value=>value?`<i class="designer-color-dot" style="background:${palette[value].hex}"></i>`:'<i class="designer-general-thumb"></i>';
        const paletteOptions=(palette,empty)=>[['',empty],...Object.entries(palette).map(([key,color])=>[key,color.label])];
        function designerColorFields(draft,knobs){
            let html=optionGroup('Cor da pintura','colors.paint',paletteOptions(EquipmentDesigner.PAINT_COLORS,'Do acabamento'),draft.colors.paint,{thumb:colorThumb(EquipmentDesigner.PAINT_COLORS),className:'is-swatches'});
            html+=optionGroup('Cor da serigrafia','colors.ink',paletteOptions(EquipmentDesigner.INK_COLORS,'Automática'),draft.colors.ink,{thumb:colorThumb(EquipmentDesigner.INK_COLORS),className:'is-swatches'});
            if(knobs)html+=optionGroup('Aro dos knobs','colors.ring',paletteOptions(EquipmentDesigner.RING_COLORS,'Do modelo'),draft.colors.ring,{thumb:colorThumb(EquipmentDesigner.RING_COLORS),className:'is-swatches'});
            return html;
        }
        // Lighting and small hardware: meter backlight, feet, rack handles and visible screws.
        function designerDetailFields(draft,speaker){
            let html='';
            if(['vu','vuSingle'].includes(draft.screen.kind))html+=optionGroup('Luz de fundo do VU','lighting.backlight',[['on','Acesa'],['off','Apagada']],draft.lighting.backlight?'on':'off',{className:'is-compact'});
            html+=optionGroup('Pés','hardware.feet',EquipmentDesigner.FEET,draft.hardware.feet,{thumb:value=>`<i class="designer-feet-thumb" data-feet="${value}"></i>`,className:'is-thumbs'});
            if(!speaker)html+=optionGroup('Alças de rack','hardware.handles',[['0','Sem alças'],['1','Com alças']],draft.hardware.handles?'1':'0',{className:'is-compact'});
            html+=optionGroup('Parafusos','hardware.screws',[['0','Ocultos'],['1','Aparentes']],draft.hardware.screws?'1':'0',{className:'is-compact'});
            return html;
        }
        // A part's own lighting: an LED ring around a knob and the colour of its LEDs.
        function designerPartLighting(block,control){
            const draft=designerDraft,ledParts=control?.knob?draft.lighting.rings.includes(block.key):['ledKey','illuminatedBar'].includes(block.style)||block.kind==='power'||block.kind==='screen';
            let html='';
            if(control?.knob){
                const full=!draft.lighting.rings.includes(block.key)&&draft.lighting.rings.length>=EquipmentDesigner.LED_RING_LIMIT;
                html+=optionGroup('Anel de LED','part-ring',[['0','Sem anel'],['1','Com anel']],draft.lighting.rings.includes(block.key)?'1':'0',{disabled:full?new Map([['1',`Até ${EquipmentDesigner.LED_RING_LIMIT} anéis por aparelho.`]]):new Map(),className:'is-compact'});
            }
            if(ledParts&&block.kind!=='screen'){
                const general=EquipmentDesigner.SCREEN_COLORS[draft.screen.color];
                html+=optionGroup('Cor dos LEDs desta peça','part-led',[['',`Geral (${general})`],...Object.entries(EquipmentDesigner.SCREEN_COLORS)],draft.lighting.leds[block.key]||'',{thumb:value=>value?`<i class="designer-dot" data-screen-color="${value}"></i>`:'<i class="designer-general-thumb"></i>',className:'is-swatches'});
            }
            return html;
        }
        function designerDecorInspector(item){
            let html=`<div class="designer-inspector-intro"><span class="app-confirm-kicker">Decoração selecionada</span><h3>${escapeHtml(EquipmentDesigner.DECOR_KINDS[item.kind])}</h3></div>`;
            if(item.kind==='text'){
                html+=`<label class="designer-caption-field">Texto<input type="text" data-decor-text maxlength="${EquipmentDesigner.DECOR_TEXT_MAX}" value="${escapeHtml(item.text)}" autocomplete="off" spellcheck="false" translate="no"></label>`;
                html+=optionGroup('Tamanho do texto','decor.size',EquipmentDesigner.TEXT_SIZES,item.size,{className:'is-compact'});
            }else if(item.kind!=='panel')html+=optionGroup('Direção','decor.vertical',[['0','Horizontal'],['1','Vertical']],item.vertical?'1':'0',{className:'is-compact'});
            html+=`<p class="designer-spec-summary">${item.w} × ${item.h} px · ${Math.round(item.w/EquipmentDesigner.PX_PER_MM)} × ${Math.round(item.h/EquipmentDesigner.PX_PER_MM)} mm</p>`;
            if(item.kind!=='text')html+='<p class="designer-hint">Arraste a alça no canto para mudar o tamanho. A decoração fica atrás das peças e pode ficar em qualquer ponto da frente.</p>';
            html+=designerAlignControl();
            return html+`<button type="button" class="designer-remove" data-designer-remove="d:${escapeHtml(item.id)}">Remover decoração</button>`;
        }
        const designerPartTitle=block=>`<div class="designer-inspector-intro"><span class="app-confirm-kicker">Peça selecionada</span><h3>${escapeHtml(block.label)}</h3></div>`;
        function designerPartInspector(block){
            const spec=designerSpec(),control=block.kind==='control'?spec.controls[block.control]:null,port=block.kind==='port'?spec.ports[block.port]:null;
            const required=control?.required||port?.required||['power','nameplate'].includes(block.kind);
            let html=designerPartTitle(block)+designerCaptionField(block)+designerSizeControl(block);
            if(block.kind==='screen')html+=optionGroup('Tipo de tela','screen.kind',designerScreenKinds(),designerDraft.screen.kind);
            html+=designerAlignControl();
            const group=control&&block.key.includes('.')?' (todas as teclas)':'';
            html+=`<button type="button" class="designer-remove" data-designer-remove="${escapeHtml(block.key)}"${required?' disabled':''}>${required?'Peça obrigatória':'Remover peça'+group}</button>`;
            return html;
        }
        // Finishing a single part: its own style (or the general one), its size and its place.
        function designerFinishPartInspector(block){
            const spec=designerSpec(),control=block.kind==='control'?spec.controls[block.control]:null;
            let html=designerPartTitle(block);
            if(control?.knob||control?.button){
                const general=control.knob?designerDraft.knob:designerDraft.button,own=designerDraft.styles[block.key]||'';
                const options=control.knob?EquipmentDesigner.KNOB_STYLES:EquipmentDesigner.BUTTON_STYLES,label=options[general];
                html+=optionGroup('Estilo desta peça','part-style',[['',`Geral (${label})`],...Object.entries(options)],own,{thumb:value=>value?(control.knob?knobThumb:buttonThumb)(value):'<i class="designer-general-thumb"></i>',className:'is-thumbs'});
            }else if(block.kind==='power')html+=optionGroup('Chave de energia','power',EquipmentDesigner.POWER_STYLES,designerDraft.power,{thumb:powerThumb,className:'is-thumbs'});
            else if(block.kind==='nameplate')html+=designerLogoFields(designerDraft);
            else if(block.kind==='screen'){
                html+=optionGroup('Tipo de tela','screen.kind',designerScreenKinds(),designerDraft.screen.kind);
                html+=optionGroup('Cor da tela','screen.color',EquipmentDesigner.SCREEN_COLORS,designerDraft.screen.color,{thumb:value=>`<i class="designer-dot" data-screen-color="${value}"></i>`,className:'is-swatches'});
            }
            return html+designerPartLighting(block,control)+designerCaptionField(block)+designerSizeControl(block)+designerAlignControl();
        }
        // Specifications: each from a bounded list; the simulation uses them for power, loads and sound.
        const specValueText=(field,value)=>field==='cutoff'&&!value?'Plena':`${String(value).replace('.',',')} ${EquipmentDesigner.SPEC_FIELDS[field].unit}`;
        function designerSpecsInspector(draft){
            const fields=Object.keys(draft.specs);
            if(!fields.length)return `<div class="designer-inspector-intro"><h3>Especificações</h3><p class="designer-hint">Este tipo de equipamento segue as especificações do aparelho de série: não há valores para ajustar.</p></div>`;
            const phones=draft.ports.some(port=>port==='phones'||port==='aux');
            let html=`<div class="designer-inspector-intro"><h3>Especificações</h3><p class="designer-hint">Os valores valem na simulação: potência e proteção contra carga baixa, saída de fones e assinatura sonora.</p></div>`;
            const field=name=>{
                const rule=EquipmentDesigner.SPEC_FIELDS[name],value=draft.specs[name];
                if(rule.values)return optionGroup(rule.label,'spec.'+name,rule.values.map(item=>[item,specValueText(name,item)]),value,{className:'is-compact'});
                return `<label class="designer-size designer-spec-range">${rule.label} <output>${value>0?'+':''}${String(value).replace('.',',')} dB</output><input type="range" data-designer-spec="${name}" min="${rule.min}" max="${rule.max}" step="${rule.step}" value="${value}"></label>`;
            };
            if(fields.includes('character')){
                const character=EquipmentDesigner.CHARACTERS[draft.specs.character];
                html+=optionGroup(EquipmentDesigner.SPEC_FIELDS.character.label,'spec.character',EquipmentDesigner.SPEC_FIELDS.character.options,draft.specs.character,{thumb:value=>`<i class="designer-character-thumb" data-character="${value}"></i>`,className:'is-thumbs'});
                html+=`<p class="designer-hint">${escapeHtml(character.note)}</p>`;
                html+=amplificationInspectorHtml({amplificationProfile:EquipmentDesigner.character(draft).voicing});
                html+=`<button type="button" class="designer-look-button" data-designer-look>Aplicar visual sugerido (${escapeHtml(character.label)})</button>`;
                if(draft.specs.character==='valve'&&!draft.tubes&&designerSpec().kind==='rack')html+='<p class="designer-hint">Uma janela de válvulas pode ser adicionada em Montar a frente.</p>';
            }
            const amp=EquipmentDesigner.ampSpec(draft);
            if(amp){
                html+=field('watts')+field('minOhms');
                html+=`<p class="designer-spec-summary">${Object.entries(amp.powerByOhms).sort((a,b)=>b[0]-a[0]).map(([ohms,watts])=>`${watts} W / ${ohms} Ω`).join(' · ')}</p>`;
            }
            if(fields.includes('activeWatts'))html+=field('activeWatts');
            if(fields.includes('crossover')){
                html+=field('crossover')+'<p class="designer-hint">Só os graves abaixo do corte saem pelo subwoofer.</p>';
                html+=`<section class="sonic-signature-panel designer-sonic-preview" aria-label="Curva da assinatura">${listeningProfilePreviewHtml(EquipmentDesigner.voicing(draft))}</section>`;
            }
            if(fields.includes('ohms'))html+=field('ohms')+field('speakerWatts');
            if(fields.includes('phonesVolts'))html+=phones?field('phonesVolts')+field('phonesOhms'):'<p class="designer-hint">Adicione uma saída de fones na montagem para ajustar a saída de fones.</p>';
            if(fields.includes('bass')){
                html+=`<fieldset class="designer-field"><legend>Assinatura sonora</legend>${field('bass')}${field('mid')}${field('treble')}</fieldset>`+field('cutoff');
                html+=`<section class="sonic-signature-panel designer-sonic-preview" aria-label="Curva da assinatura">${listeningProfilePreviewHtml(EquipmentDesigner.voicing(draft))}</section>`;
            }
            return html;
        }
        // Every part the base can fit, grouped; fitted parts are selected from here, others added.
        function renderDesignerParts(shape){
            const draft=designerDraft,spec=designerSpec(),fitted=new Set(shape.blocks.map(block=>block.key));
            const item=(key,label,glyph,{required=false,screen=null}={})=>{
                const control=EquipmentDesigner.controlOfKey(key),on=screen?draft.screen.kind===screen:control?draft.controls.includes(control):fitted.has(key),state=required?'locked':on?'on':'off';
                const status=required?'obrigatória':on?'na frente':'adicionar';
                const selected=control?EquipmentDesigner.controlOfKey(designerSelected)===control:designerSelected===key;
                return `<li class="designer-part-row"><button type="button" class="designer-part" data-part="${key}"${screen?` data-screen="${screen}"`:''} data-state="${state}" aria-pressed="${String(on&&selected)}"><i class="designer-glyph is-${glyph}" aria-hidden="true"></i><span>${escapeHtml(label)}</span><small>${status}</small></button>${on&&!required?`<button type="button" class="designer-part-remove" data-designer-remove="${key}" aria-label="Remover ${escapeHtml(label)}" title="Remover">${designerIcon('M6 6l12 12M18 6 6 18')}</button>`:''}</li>`;
            };
            const group=(title,items)=>items.length?`<section class="designer-part-group"><h3>${title}</h3><ul>${items.join('')}</ul></section>`:'';
            const controls=Object.entries(spec.controls).map(([key,control])=>item('c:'+key,control.label,control.knob?'knob':control.tray?'tray':'key',{required:control.required}));
            const screens=spec.kind==='speaker'?[]:Object.entries(EquipmentDesigner.SCREEN_KINDS).filter(([kind])=>kind!=='none'&&(kind!=='readout'||spec.readout)).map(([kind,label])=>item('screen',label,'screen',{screen:kind}));
            const ports=Object.entries(spec.ports).map(([key,port])=>item('p:'+key,port.label,'port',{required:port.required}));
            const fixed=[...(spec.kind==='rack'||!spec.noPower?[item('power','Chave de energia','key',{required:true})]:[]),...(spec.kind==='rack'?[item('nameplate','Placa com o nome','plate',{required:true})]:[])];
            if(spec.kind==='rack'&&draft.specs.character==='valve')screens.push(item('tubes','Janela de válvulas','screen'));
            const full=draft.decor.length>=EquipmentDesigner.DECOR_LIMIT;
            const decor=Object.entries(EquipmentDesigner.DECOR_KINDS).map(([kind,label])=>{const count=draft.decor.filter(entry=>entry.kind===kind).length;
                return `<li class="designer-part-row"><button type="button" class="designer-part" data-decor-add="${kind}" data-state="${count?'on':'off'}"${full?' disabled':''} title="Adicionar ${escapeHtml(label.toLowerCase())}"><i class="designer-glyph is-decor-${kind}" aria-hidden="true"></i><span>${escapeHtml(label)}</span><small>${count?`${count} na frente`:'adicionar'}</small></button></li>`;});
            designerParts.innerHTML=`<p class="designer-parts-intro">Clique para adicionar ou arraste para a frente.</p>`+group('Fixas',fixed)+group('Controles',controls)+group('Tela',screens)+group('Conexões',ports)
                +group('Decoração',decor)+(full?`<p class="designer-hint">Até ${EquipmentDesigner.DECOR_LIMIT} itens de decoração.</p>`:'');
            AudioSystemLanguage.translateTree?.(designerParts);
        }
        function updateDesignerChrome(){
            const draft=designerDraft,errors=EquipmentDesigner.validate(draft),shape=designerShape();
            const text=designerNotice?.text||errors[0]||(shape.blocks.length===1?'Tudo cabe na frente · 1 peça':`Tudo cabe na frente · ${shape.blocks.length} peças`);
            designerStatus.textContent=text;
            designerStatus.dataset.kind=designerNotice?designerNotice.kind:errors.length?'error':'ok';
            $designer('[data-designer-summary]').textContent=`${designerSpec().label} · ${draft.width} × ${draft.height} mm`;
            designerDialog.querySelectorAll('[data-designer-step]').forEach(button=>{const index=Number(button.dataset.designerStep);button.setAttribute('aria-current',String(index===designerPhase));button.classList.toggle('is-done',index<designerPhase);});
            const existing=designLibrary.has(draft.id);
            $designer('[data-designer-back]').hidden=designerPhase===0;
            $designer('[data-designer-next]').hidden=designerPhase===FINISH_PHASE;
            $designer('[data-designer-next]').textContent=designerPhase===FINISH_PHASE?'':`Avançar: ${DESIGN_PHASES[designerPhase+1]}`;
            $designer('[data-designer-save]').hidden=designerPhase!==FINISH_PHASE&&!existing;
            $designer('[data-designer-save]').disabled=errors.length>0;
            $designer('[data-designer-undo]').disabled=!designerHistory.length;$designer('[data-designer-redo]').disabled=!designerFuture.length;
            $designer('[data-designer-arrange]').hidden=designerPhase!==BUILD_PHASE;$designer('[data-designer-arrange]').disabled=!designerFrozen();
            designerDialog.querySelectorAll('[data-designer-view]').forEach(button=>button.setAttribute('aria-pressed',String(button.dataset.designerView===designerViewMode())));
            AudioSystemLanguage.translateTree?.($designer('.designer-topbar'));
        }

        // Canvas: the unit at a scale that fills the stage, the blueprint over it, and the part handles.
        const scheduleDesignerPreview=()=>{if(!designerPreviewFrame)designerPreviewFrame=requestAnimationFrame(renderDesignerPreview);};
        function designerFitScale(shape){
            const room={w:designerPreview.clientWidth-144,h:designerPreview.clientHeight-176};
            return Math.max(.15,Math.min(1.6,room.w/shape.widthPx,room.h/shape.heightPx));
        }
        function renderDesignerPreview(){
            designerPreviewFrame=0;
            if(!designerDialog.open||!designerDraft)return;
            const shape=designerShape(),blueprint=designerViewMode()==='blueprint',building=designerArranging();
            const preview=createDevice(designerSpec().type,0,0,null,true,designerDraft);
            if(!preview)return;
            const el=preview.el;el.classList.remove('catalog-placement-preview');el.querySelector('.catalog-placement-label')?.remove();
            el.hidden=false;Object.assign(el.style,{left:'0',top:'0',position:'absolute',transform:'none'});
            designerScale=designerFitScale(shape)*designerZoom;
            Object.assign(designerFrame.style,{width:shape.widthPx*designerScale+'px',height:shape.heightPx*designerScale+'px'});
            Object.assign(designerInner.style,{width:shape.widthPx+'px',height:shape.heightPx+'px',transform:`scale(${designerScale.toFixed(4)})`});
            designerPreview.classList.toggle('is-blueprint',blueprint);designerPreview.classList.toggle('is-building',building);
            const overlay=document.createElement('div');overlay.className='designer-handles';
            Object.assign(overlay.style,{width:shape.widthPx+'px',height:shape.heightPx+'px'});
            const area=document.createElement('div');area.className='designer-area';
            Object.assign(area.style,{left:shape.area.x+'px',top:shape.area.y+'px',width:shape.area.w+'px',height:shape.area.h+'px',backgroundSize:`${shape.grid}px ${shape.grid}px`});
            area.innerHTML='<span class="designer-area-label">Área útil</span>';overlay.appendChild(area);
            if(building)for(const item of designerDraft.decor){
                const handle=document.createElement('button');handle.type='button';handle.className=`designer-handle is-decor is-decor-${item.kind}`;handle.dataset.block='d:'+item.id;
                Object.assign(handle.style,{left:item.x+'px',top:item.y+'px',width:item.w+'px',height:item.h+'px'});
                const label=EquipmentDesigner.DECOR_KINDS[item.kind]+(item.kind==='text'?`: ${item.text}`:'');
                handle.setAttribute('aria-label',`Mover ${label}`);handle.title=label;handle.setAttribute('aria-pressed',String(designerSelected==='d:'+item.id));
                if(designerSelected==='d:'+item.id&&item.kind!=='text'){const grip=document.createElement('span');grip.className='designer-resize';grip.dataset.resize='d:'+item.id;grip.title='Arraste para mudar o tamanho';handle.appendChild(grip);}
                overlay.appendChild(handle);
            }
            if(building)for(const block of shape.blocks){
                const handle=document.createElement('button');handle.type='button';handle.className='designer-handle';handle.dataset.block=block.key;
                Object.assign(handle.style,{left:block.x+'px',top:block.y+'px',width:block.w+'px',height:block.h+'px'});
                handle.setAttribute('aria-label',`Mover ${block.label}`);handle.title=block.label;
                handle.setAttribute('aria-pressed',String(designerSelected===block.key));
                if(designerSelected===block.key&&block.sizable){const grip=document.createElement('span');grip.className='designer-resize';grip.dataset.resize=block.key;grip.title='Arraste para mudar o tamanho';handle.appendChild(grip);}
                overlay.appendChild(handle);
            }
            designerInner.replaceChildren(el,...(blueprint?[designBlueprint(designerDraft,shape)]:[]),overlay);
            AudioSystemLanguage.translateTree?.(overlay);
            if(designerFocusBlock){overlay.querySelector(`.designer-handle[data-block="${CSS.escape(designerFocusBlock)}"]`)?.focus({preventScroll:true});designerFocusBlock=null;}
            designerPreview.setAttribute('aria-label',`Prévia: ${designDisplayName(designerDraft)}, ${designerDraft.width} × ${designerDraft.height} mm`);
            updateDesignerChrome();
        }
        // A line drawing of the front, built from the same blocks the unit uses, with its measurements.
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
                const ratio={full:.7,woofer:.66,mid:.44,tweeter:.22},kinds=EquipmentDesigner.driverKinds(design);
                const limit=(Math.max(40,plateTop-18)-16)*.46;
                kinds.forEach(kind=>{const size=Math.min(shape.widthPx*ratio[kind],limit);const driver=make('blueprint-driver','span');Object.assign(driver.style,{width:size+'px',height:size+'px'});baffle.appendChild(driver);});
                const plate=box(make('blueprint-zone blueprint-plate'),12,plateTop,shape.widthPx-24,28);plate.setAttribute('translate','no');plate.append(label(design.brand),label(design.name));
                root.append(baffle,plate,box(make('blueprint-zone'),8,shape.panelTop,shape.widthPx-16,shape.heightPx-8-shape.panelTop));
            }
            if(shape.deck){const deck=box(make('blueprint-zone blueprint-deck'),shape.deck.x,shape.deck.y,shape.deck.w,shape.deck.h);deck.append(label(spec.deck.label));root.appendChild(deck);}
            for(const item of design.decor){
                const node=box(make(`blueprint-decor is-${item.kind}`),item.x,item.y,item.w,item.h);node.dataset.block='d:'+item.id;
                if(item.kind==='text'){node.textContent=item.text;node.dataset.size=item.size;node.setAttribute('translate','no');}
                root.appendChild(node);
            }
            for(const block of shape.blocks){
                const node=box(make('blueprint-block blueprint-block-'+block.kind),block.x,block.y,block.w,block.h);node.dataset.block=block.key;
                if(block.kind==='control'){
                    const control=spec.controls[block.control],row=make('blueprint-parts');
                    block.elements.forEach(()=>{const part=make(control.knob?'blueprint-knob':control.tray?'blueprint-tray':control.box?'blueprint-box':'blueprint-key','span');Object.assign(part.style,{width:block.part.w+'px',height:block.part.h+'px'});row.appendChild(part);});
                    node.append(row,label(block.caption||control.short||control.label));
                }else if(block.kind==='port'){
                    const group=spec.ports[block.port],row=make('blueprint-parts blueprint-ports');
                    group.nodes.forEach(()=>row.appendChild(make(group.wide?'blueprint-socket is-wide':'blueprint-socket','span')));
                    node.append(row,label(group.short||group.label));
                }else if(block.kind==='power'){
                    const part=make('blueprint-key','span');Object.assign(part.style,{width:block.switch.w+'px',height:block.switch.h+'px'});node.appendChild(part);
                }else if(block.kind==='nameplate'){node.setAttribute('translate','no');node.append(label(design.brand||' '),label(design.name));}
                else if(block.kind==='screen')node.append(label(EquipmentDesigner.SCREEN_KINDS[design.screen.kind]));
                root.appendChild(node);
            }
            return root;
        }

        // Dragging: the part follows the pointer on the grid, never outside the usable area. A ghost
        // shows the drop: green where it is free, amber where it pushes neighbours (shown where they
        // will go), red where nothing can make room.
        function designerPoint(event){
            const rect=designerInner.getBoundingClientRect();
            return {x:(event.clientX-rect.left)/designerScale,y:(event.clientY-rect.top)/designerScale};
        }
        function designerGhost(result,block,shape){
            const overlay=designerInner.querySelector('.designer-handles');if(!overlay)return;
            overlay.querySelectorAll('.designer-ghost').forEach(node=>node.remove());
            const make=(rect,className,text='')=>{const node=document.createElement('div');node.className='designer-ghost '+className;Object.assign(node.style,{left:rect.x+'px',top:rect.y+'px',width:rect.w+'px',height:rect.h+'px'});if(text){const tag=document.createElement('span');tag.textContent=text;node.appendChild(tag);}overlay.appendChild(node);return node;};
            const cell=result.cell,rect={x:shape.area.x+cell.x*shape.grid,y:shape.area.y+cell.y*shape.grid,w:result.block?.w??block.w,h:result.block?.h??block.h};
            if(result.error){make(rect,'is-blocked','Sem espaço aqui');return 'blocked';}
            for(const key of result.displaced){const moved=result.shape.blocks.find(item=>item.key===key);if(moved)make(moved,'is-displaced');}
            const pushed=result.displaced.length;
            make(rect,pushed?'is-push':'is-free',pushed?(pushed===1?'Empurra 1 peça':`Empurra ${pushed} peças`):'Solte aqui');
            AudioSystemLanguage.translateTree?.(overlay);
            return pushed?'push':'free';
        }
        // Alignment guides: magenta lines where the dragged part lines up with the area or another part.
        function designerGuides(guides){
            const overlay=designerInner.querySelector('.designer-handles');if(!overlay)return;
            overlay.querySelectorAll('.designer-guide').forEach(node=>node.remove());
            for(const guide of guides){
                const line=document.createElement('div');line.className=`designer-guide is-${guide.axis}${guide.area?' is-area':''}`;
                Object.assign(line.style,guide.axis==='x'?{left:guide.at+'px',top:guide.from-6+'px',height:guide.to-guide.from+12+'px'}:{top:guide.at+'px',left:guide.from-6+'px',width:guide.to-guide.from+12+'px'});
                overlay.appendChild(line);
            }
        }
        const designerFrontRect=shape=>({x:0,y:0,w:shape.widthPx,h:shape.heightPx,area:true});
        // Decoration moves freely by the pixel over the whole front, with the same guides.
        function startDecorDrag(event,key){
            const shape=designerShape(),item=designerDecorOf(key);if(!item)return;
            const point=designerPoint(event),grab={x:point.x-item.x,y:point.y-item.y};
            const nodes=[...designerInner.querySelectorAll(`[data-block="${CSS.escape(key)}"],.device-node [data-decor="${CSS.escape(item.id)}"]`)];
            const extra=[designerFrontRect(shape),...designerDraft.decor.filter(other=>other.id!==item.id)];
            designerPreview.classList.add('is-arranging');let at={x:item.x,y:item.y};
            designerDrag={key,move(ev){
                const p=designerPoint(ev),rect={x:p.x-grab.x,y:p.y-grab.y,w:item.w,h:item.h};
                const snap=ev.altKey?{x:Math.round(rect.x),y:Math.round(rect.y),guides:[]}:EquipmentDesigner.snapGuides(shape,key,rect,5/Math.max(.4,designerScale),extra);
                at={x:Math.max(0,Math.min(shape.widthPx-item.w,Math.round(snap.x))),y:Math.max(0,Math.min(shape.heightPx-item.h,Math.round(snap.y)))};
                nodes.forEach(node=>{node.style.left=at.x+'px';node.style.top=at.y+'px';});
                designerGuides(at.x===Math.round(snap.x)&&at.y===Math.round(snap.y)?snap.guides:[]);
            },finish(commit){
                designerDrag=null;designerPreview.classList.remove('is-arranging');designerGuides([]);
                if(commit&&(at.x!==item.x||at.y!==item.y)){designerSelected=key;designerFocusBlock=key;designerCommit(EquipmentDesigner.updateDecor(designerDraft,item.id,at));return;}
                scheduleDesignerPreview();
            }};
            designerDrag.move(event);
        }
        function startDecorResize(event,key){
            const item=designerDecorOf(key);if(!item)return;
            const start=designerPoint(event),nodes=[...designerInner.querySelectorAll(`[data-block="${CSS.escape(key)}"],.device-node [data-decor="${CSS.escape(item.id)}"]`)];
            const shape=designerShape();let size={w:item.w,h:item.h};
            designerPreview.classList.add('is-arranging');
            designerDrag={key,move(ev){
                const p=designerPoint(ev),dx=Math.round(p.x-start.x),dy=Math.round(p.y-start.y);
                if(item.kind==='panel')size={w:Math.max(24,Math.min(shape.widthPx-item.x,item.w+dx)),h:Math.max(12,Math.min(shape.heightPx-item.y,item.h+dy))};
                else if(item.vertical)size={w:item.w,h:Math.max(16,Math.min(shape.heightPx-item.y,item.h+dy))};
                else size={w:Math.max(16,Math.min(shape.widthPx-item.x,item.w+dx)),h:item.h};
                nodes.forEach(node=>{node.style.width=size.w+'px';node.style.height=size.h+'px';});
            },finish(commit){
                designerDrag=null;designerPreview.classList.remove('is-arranging');
                if(commit&&(size.w!==item.w||size.h!==item.h)){designerCommit(EquipmentDesigner.updateDecor(designerDraft,item.id,size));return;}
                scheduleDesignerPreview();
            }};
        }
        function startDesignerDrag(event,key,{base=designerDraft,adding=false,offset=null}={}){
            if(key.startsWith('d:'))return startDecorDrag(event,key);
            const shape=EquipmentDesigner.layout(base),block=shape.blocks.find(item=>item.key===key);if(!block)return;
            const point=designerPoint(event),grab=offset||{x:point.x-block.x,y:point.y-block.y};
            const handle=designerInner.querySelector(`.designer-handle[data-block="${CSS.escape(key)}"]`);
            designerPreview.classList.add('is-arranging');handle?.classList.add('is-dragging');
            designerInner.querySelectorAll(`.designer-blueprint [data-block="${CSS.escape(key)}"],.device-node [data-block="${CSS.escape(key)}"]`).forEach(node=>node.classList.add('is-lifted'));
            const cache=new Map();let last=null;
            designerDrag={key,base,adding,shape,block,
                move(ev){
                    // Smart guides snap the part to the area and to other parts; Alt places it freely.
                    const p=designerPoint(ev),rect={x:p.x-grab.x,y:p.y-grab.y,w:block.w,h:block.h};
                    const snap=ev.altKey?{cell:{x:Math.round((rect.x-shape.area.x)/shape.grid*8)/8,y:Math.round((rect.y-shape.area.y)/shape.grid*8)/8},guides:[]}:EquipmentDesigner.snapGuides(shape,key,rect,5/Math.max(.4,designerScale),base.decor);
                    const cell=snap.cell,id=cell.x+','+cell.y;if(id===this.cellId)return;this.cellId=id;
                    if(!cache.has(id)){const result=EquipmentDesigner.moveBlock(base,key,cell);result.block=result.shape?.blocks.find(item=>item.key===key);cache.set(id,result);}
                    last=cache.get(id);this.state=designerGhost(last,block,shape);
                    designerGuides(last.cell&&(cell.x!==last.cell.x||cell.y!==last.cell.y)?[]:snap.guides);
                    this.outside=adding&&!designerPreview.contains(document.elementFromPoint(ev.clientX,ev.clientY));
                },
                finish(commit){
                    designerDrag=null;designerPreview.classList.remove('is-arranging');designerGuides([]);
                    if(commit&&last&&!last.error&&!this.outside){designerSelected=key;designerFocusBlock=key;designerNotice=null;designerCommit(last.design);return;}
                    if(commit&&last?.error)noticeDesigner('Sem espaço nesse lugar: as peças não podem se sobrepor nem sair da área útil.','error');
                    else if(adding&&this.outside)noticeDesigner('Peça não adicionada: solte-a sobre a frente.');
                    scheduleDesignerPreview();
                }};
            designerDrag.move(event);
        }
        function startDesignerResize(event,key){
            const shape=designerShape(),block=shape.blocks.find(item=>item.key===key);if(!block)return;
            const start=designerPoint(event),initial=designerDraft.sizes[key]||100;let last=null,value=initial;
            designerPreview.classList.add('is-arranging');
            designerDrag={key,move(ev){
                const p=designerPoint(ev),grow=Math.max(p.x-start.x,p.y-start.y);
                const next=Math.max(EquipmentDesigner.SIZE_MIN,Math.min(EquipmentDesigner.SIZE_MAX,Math.round(initial*(1+grow/Math.max(24,block.w))/EquipmentDesigner.SIZE_STEP)*EquipmentDesigner.SIZE_STEP));
                if(next===value&&last)return;value=next;
                const result=EquipmentDesigner.resizeBlock(designerDraft,key,next);
                if(result.error)result.cell=result.cell||designerCellOf(shape,block);
                result.block=result.shape?.blocks.find(item=>item.key===key);
                this.state=designerGhost(result,block,shape);if(!result.error)last=result;
                const output=designerForm.querySelector('.designer-size output');if(output)output.textContent=(result.error?(last?designerDraftSize(last.design,key):initial):next)+'%';
            },finish(commit){
                designerDrag=null;designerPreview.classList.remove('is-arranging');
                if(commit&&last){designerCommit(last.design);return;}
                scheduleDesignerPreview();
            }};
        }
        const designerCellOf=(shape,block)=>({x:Math.round((block.x-shape.area.x)/shape.grid*8)/8,y:Math.round((block.y-shape.area.y)/shape.grid*8)/8});
        const designerDraftSize=(design,key)=>design.sizes?.[key]||100;
        designerPreview.addEventListener('pointerdown',event=>{
            if(event.button!==0||!designerArranging())return;
            const grip=event.target.closest('[data-resize]'),handle=event.target.closest('.designer-handle');
            if(!handle){if(designerSelected&&!event.target.closest('.designer-canvas-tools')){designerSelected=null;renderDesignerPanels();scheduleDesignerPreview();}return;}
            event.preventDefault();handle.focus({preventScroll:true});designerPreview.setPointerCapture(event.pointerId);
            const key=handle.dataset.block,origin={x:event.clientX,y:event.clientY};
            if(grip){if(key.startsWith('d:'))startDecorResize(event,key);else startDesignerResize(event,key);return;}
            let started=false;
            const move=ev=>{
                if(!started){if(Math.hypot(ev.clientX-origin.x,ev.clientY-origin.y)<4)return;started=true;startDesignerDrag(event,key);}
                designerDrag?.move(ev);
            };
            const up=ev=>{
                designerPreview.removeEventListener('pointermove',move);designerPreview.removeEventListener('pointerup',up);designerPreview.removeEventListener('pointercancel',up);
                if(!started){designerSelected=key;designerFocusBlock=key;renderDesignerPanels();scheduleDesignerPreview();return;}
                designerDrag?.finish(ev.type==='pointerup');
            };
            designerPreview.addEventListener('pointermove',move);designerPreview.addEventListener('pointerup',up);designerPreview.addEventListener('pointercancel',up);
        });
        designerPreview.addEventListener('pointermove',event=>{if(designerDrag&&!designerDrag.base)designerDrag.move(event);});
        designerPreview.addEventListener('pointerup',event=>{if(designerDrag&&!designerDrag.base)designerDrag.finish(event.type==='pointerup');});
        // Keyboard: arrows move a cell (Shift: four), pushing neighbours; Delete removes; Escape deselects.
        designerPreview.addEventListener('keydown',event=>{
            const handle=event.target.closest('.designer-handle');if(!handle)return;
            const key=handle.dataset.block;
            if(event.key==='Delete'||event.key==='Backspace'){event.preventDefault();removeDesignerPart(key);return;}
            if(event.key==='Escape'&&designerSelected){event.preventDefault();event.stopPropagation();designerSelected=null;designerFocusBlock=key;renderDesignerPanels();scheduleDesignerPreview();return;}
            const step={ArrowLeft:[-1,0],ArrowRight:[1,0],ArrowUp:[0,-1],ArrowDown:[0,1]}[event.key];if(!step)return;
            event.preventDefault();
            const decor=designerDecorOf(key);
            if(decor){const distance=event.shiftKey?8:1;designerSelected=key;designerFocusBlock=key;designerCommit(EquipmentDesigner.updateDecor(designerDraft,decor.id,{x:decor.x+step[0]*distance,y:decor.y+step[1]*distance}));return;}
            const shape=designerShape(),block=shape.blocks.find(item=>item.key===key),distance=event.shiftKey?4:1,limits=EquipmentDesigner.cellLimits(shape,key);
            const origin=designerCellOf(shape,block),cell={x:origin.x+step[0]*distance,y:origin.y+step[1]*distance};
            if(cell.x<0||cell.y<0||cell.x>limits.maxX||cell.y>limits.maxY){
                if(origin.x===Math.max(0,Math.min(limits.maxX,cell.x))&&origin.y===Math.max(0,Math.min(limits.maxY,cell.y))){noticeDesigner('A peça já está no limite da área útil.');return;}
            }
            const result=EquipmentDesigner.moveBlock(designerDraft,key,cell);
            if(result.error){noticeDesigner('Sem espaço nessa direção.','error');return;}
            designerSelected=key;designerFocusBlock=key;designerNotice=null;designerCommit(result.design);
        });

        function addDesignerPart(button){
            const key=button.dataset.part,screen=button.dataset.screen,draft=designerDraft;
            if(screen)return designerApply({screen:{...draft.screen,kind:screen}})&&selectAdded('screen');
            if(key==='tubes')return designerApply({tubes:true})&&selectAdded(key);
            if(key.startsWith('c:'))return designerApply({controls:[...draft.controls,key.slice(2)]})&&selectAdded(key);
            if(key.startsWith('p:'))return designerApply({ports:[...draft.ports,key.slice(2)]})&&selectAdded(key);
        }
        // The block a parts-list entry stands for: a control with several elements selects its first one.
        const designerBlockFor=key=>{const control=EquipmentDesigner.controlOfKey(key);return control?designerShape().blocks.find(block=>block.control===control)?.key||key:key;};
        function selectAdded(key){key=designerBlockFor(key);designerSelected=key;designerFocusBlock=key;renderDesignerPanels();return true;}
        function withPart(design,button){
            const key=button.dataset.part,screen=button.dataset.screen;
            if(screen)return {...design,screen:{...design.screen,kind:screen}};
            if(key==='tubes')return {...design,tubes:true};
            if(key.startsWith('c:'))return {...design,controls:[...design.controls,key.slice(2)]};
            return {...design,ports:[...design.ports,key.slice(2)]};
        }
        // Removing one element of a multi-part control (an input key) removes the whole control.
        function removeDesignerPart(key){
            if(key.startsWith('d:')){
                if(designerSelected===key)designerSelected=null;
                designerCommit(EquipmentDesigner.removeDecor(designerDraft,key.slice(2)));designerPreview.querySelector('.designer-handle')?.focus({preventScroll:true});return;
            }
            const spec=designerSpec(),draft=designerDraft,control=EquipmentDesigner.controlOfKey(key);
            const required=control?spec.controls[control]?.required:key.startsWith('p:')?spec.ports[key.slice(2)]?.required:key!=='screen'&&key!=='tubes';
            if(required){noticeDesigner('Esta peça é obrigatória para o tipo de equipamento.');return;}
            const layout={...draft.layout},sizes={...draft.sizes},styles={...draft.styles};
            for(const store of [layout,sizes,styles])for(const name of Object.keys(store))if(name===key||(control&&EquipmentDesigner.controlOfKey(name)===control))delete store[name];
            if(designerSelected&&(designerSelected===key||(control&&EquipmentDesigner.controlOfKey(designerSelected)===control)))designerSelected=null;
            if(key==='screen')designerCommit({...draft,screen:{...draft.screen,kind:'none'},layout,sizes});
            else if(key==='tubes')designerCommit({...draft,tubes:false,layout,sizes});
            else if(control)designerCommit({...draft,controls:draft.controls.filter(item=>item!==control),layout,sizes,styles});
            else designerCommit({...draft,ports:draft.ports.filter(item=>item!==key.slice(2)),layout});
            designerPreview.querySelector('.designer-handle')?.focus({preventScroll:true});
        }
        // Parts list: click adds or selects; dragging an absent part onto the canvas places it there.
        designerParts.addEventListener('click',event=>{
            const remove=event.target.closest('[data-designer-remove]');if(remove){removeDesignerPart(remove.dataset.designerRemove);return;}
            const add=event.target.closest('[data-decor-add]');
            if(add){
                const result=EquipmentDesigner.addDecor(designerDraft,add.dataset.decorAdd);if(!result)return;
                designerSelected='d:'+result.id;designerFocusBlock=designerSelected;designerCommit(result.design);return;
            }
            const button=event.target.closest('.designer-part');if(!button||button.dataset.dragged)return;
            if(button.dataset.state==='off'){addDesignerPart(button);return;}
            const key=designerBlockFor(button.dataset.screen?'screen':button.dataset.part);
            designerSelected=key;designerFocusBlock=key;renderDesignerPanels();scheduleDesignerPreview();
        });
        designerParts.addEventListener('pointerdown',event=>{
            const button=event.target.closest('.designer-part[data-state="off"]:not([data-decor-add])');if(!button||event.button!==0)return;
            delete button.dataset.dragged;
            const origin={x:event.clientX,y:event.clientY};let base=null;
            const move=ev=>{
                if(!base){
                    if(Math.hypot(ev.clientX-origin.x,ev.clientY-origin.y)<6)return;
                    const candidate=EquipmentDesigner.normalize(withPart({...designerDraft,layout:designerFrozen()?designerDraft.layout:EquipmentDesigner.freeze(designerDraft)},button));
                    if(!EquipmentDesigner.layout(candidate).fits){noticeDesigner('Não há espaço na frente para mais esta peça. Aumente a frente ou remova outra.','error');cleanup();return;}
                    base=candidate;button.dataset.dragged='1';
                    const part=button.dataset.screen?'screen':button.dataset.part,control=EquipmentDesigner.controlOfKey(part);
                    const block=EquipmentDesigner.layout(base).blocks.find(item=>control?item.control===control:item.key===part),key=block?.key;
                    if(!block){cleanup();return;}
                    startDesignerDrag(ev,key,{base,adding:true,offset:{x:block.w/2,y:block.h/2}});
                }
                designerDrag?.move(ev);
            };
            const up=ev=>{cleanup();if(base)designerDrag?.finish(ev.type==='pointerup');setTimeout(()=>delete button.dataset.dragged,0);};
            const cleanup=()=>{window.removeEventListener('pointermove',move);window.removeEventListener('pointerup',up);window.removeEventListener('pointercancel',up);};
            window.addEventListener('pointermove',move);window.addEventListener('pointerup',up);window.addEventListener('pointercancel',up);
        });

        // Inspector actions.
        designerForm.addEventListener('click',event=>{
            const remove=event.target.closest('[data-designer-remove]');if(remove){removeDesignerPart(remove.dataset.designerRemove);return;}
            const align=event.target.closest('[data-designer-align]');
            const alignDecor=align&&designerDecorOf(designerSelected);
            if(alignDecor){
                const shape=designerShape(),maxX=shape.widthPx-alignDecor.w,maxY=shape.heightPx-alignDecor.h;
                const target={left:{x:shape.area.x},center:{x:Math.round(maxX/2)},right:{x:shape.area.x+shape.area.w-alignDecor.w},top:{y:shape.area.y},middle:{y:Math.round(maxY/2)},bottom:{y:shape.area.y+shape.area.h-alignDecor.h}}[align.dataset.designerAlign];
                designerFocusBlock=designerSelected;designerCommit(EquipmentDesigner.updateDecor(designerDraft,alignDecor.id,target));return;
            }
            if(align&&designerSelected){
                const shape=designerShape(),block=shape.blocks.find(item=>item.key===designerSelected),limits=EquipmentDesigner.cellLimits(shape,designerSelected);
                const cell=designerCellOf(shape,block),half=value=>Math.round(value*4)/8;
                const target={left:{x:0},center:{x:half(limits.maxX)},right:{x:limits.maxX},top:{y:0},middle:{y:half(limits.maxY)},bottom:{y:limits.maxY}}[align.dataset.designerAlign];
                const result=EquipmentDesigner.moveBlock(designerDraft,designerSelected,{...cell,...target});
                if(result.error)noticeDesigner('Sem espaço para alinhar ali.','error');else{designerFocusBlock=designerSelected;designerCommit(result.design);}
                return;
            }
            if(event.target.closest('[data-designer-look]')){
                const look=EquipmentDesigner.suggestedLook(designerDraft);
                if(look&&designerApply(look))noticeDesigner(`Visual sugerido aplicado: ${EquipmentDesigner.CHARACTERS[designerDraft.specs.character].label}. Ajuste em Acabamento.`);
                return;
            }
            const option=event.target.closest('button[data-field]');if(!option||option.disabled)return;
            const field=option.dataset.field,value=option.dataset.value;
            if(field==='base'){
                if(value===designerDraft.base)return;
                const previous=designerDraft,next=EquipmentDesigner.defaults(value);
                next.brand=previous.brand;if(previous.name!==designerSpec().label)next.name=previous.name;
                designerSelected=null;designerCommit(next);return;
            }
            if(field==='part-style'){
                const result=EquipmentDesigner.restyleBlock(designerDraft,designerSelected,value||null);
                if(result.error)noticeDesigner('Não há espaço na frente para este estilo aqui. Libere espaço ao redor da peça.','error');
                else{designerFocusBlock=designerSelected;designerCommit(result.design);}
                return;
            }
            if(field.startsWith('colors.')){designerApply({colors:{...designerDraft.colors,[field.slice(7)]:value}});return;}
            if(field==='lighting.backlight'){designerApply({lighting:{...designerDraft.lighting,backlight:value==='on'}});return;}
            if(field.startsWith('hardware.')){
                const name=field.slice(9);
                designerApply({hardware:{...designerDraft.hardware,[name]:name==='feet'?value:value==='1'}},{refusal:'Com as alças não sobra espaço para as peças. Aumente a frente ou remova uma peça.'});return;
            }
            if(field==='part-ring'){
                const rings=designerDraft.lighting.rings.filter(key=>key!==designerSelected);if(value==='1')rings.push(designerSelected);
                designerFocusBlock=designerSelected;designerApply({lighting:{...designerDraft.lighting,rings}});return;
            }
            if(field==='part-led'){
                const leds={...designerDraft.lighting.leds};if(value)leds[designerSelected]=value;else delete leds[designerSelected];
                designerFocusBlock=designerSelected;designerApply({lighting:{...designerDraft.lighting,leds}});return;
            }
            if(field.startsWith('logo.')){designerApply({logo:{...designerDraft.logo,[field.slice(5)]:value}},{refusal:'A marca com este estilo não cabe na frente. Libere espaço ao redor da placa.'});return;}
            if(field.startsWith('decor.')){
                const item=designerDecorOf(designerSelected);if(!item)return;
                const name=field.slice(6),patch=name==='vertical'?{vertical:value==='1',w:item.h,h:item.w}:{[name]:value};
                designerCommit(EquipmentDesigner.updateDecor(designerDraft,item.id,patch));return;
            }
            if(field.startsWith('spec.')){const name=field.slice(5);designerApply({specs:{...designerDraft.specs,[name]:EquipmentDesigner.SPEC_FIELDS[name].options?value:Number(value)}});return;}
            if(field.startsWith('screen.'))designerApply({screen:{...designerDraft.screen,[field.slice(7)]:value}});
            else if(['width','height'].includes(field))designerApply({[field]:Number(value)});
            else designerApply({[field]:field==='drivers'?Number(value):value});
        });
        designerForm.addEventListener('input',event=>{
            const text=event.target.closest('input[type="text"][data-field]');
            if(text){
                if(!designerTyping){designerTyping=true;designerHistory.push(JSON.stringify(designerDraft));designerFuture=[];}
                designerDraft=EquipmentDesigner.normalize({...designerDraft,[text.dataset.field]:text.value,id:designerDraft.id});
                if(!designerDraft.layout||!EquipmentDesigner.layout(designerDraft).fits)designerDraft={...designerDraft,layout:{}};
                updateDesignerChrome();scheduleDesignerPreview();return;
            }
            const decorText=event.target.closest('input[data-decor-text]'),item=decorText&&designerDecorOf(designerSelected);
            if(item){
                if(!designerTyping){designerTyping=true;designerHistory.push(JSON.stringify(designerDraft));designerFuture=[];}
                designerDraft=EquipmentDesigner.updateDecor(designerDraft,item.id,{text:decorText.value});
                updateDesignerChrome();scheduleDesignerPreview();return;
            }
            const tone=event.target.closest('input[data-designer-spec]');
            if(tone){
                const value=Number(tone.value);tone.previousElementSibling.textContent=`${value>0?'+':''}${String(value).replace('.',',')} dB`;
                designerCommit({...designerDraft,specs:{...designerDraft.specs,[tone.dataset.designerSpec]:value}},{rerender:false});
                const preview=designerForm.querySelector('.designer-sonic-preview');if(preview)preview.innerHTML=listeningProfilePreviewHtml(EquipmentDesigner.voicing(designerDraft));
                return;
            }
            const range=event.target.closest('input[data-designer-size]');if(!range)return;
            const key=range.dataset.designerSize,result=EquipmentDesigner.resizeBlock(designerDraft,key,Number(range.value));
            if(result.error){range.value=String(designerDraftSize(designerDraft,key));noticeDesigner('Não há espaço na frente para esta peça maior. Libere espaço ou aumente a frente.','error');return;}
            range.previousElementSibling.textContent=range.value+'%';
            designerCommit(result.design,{rerender:false});
        });
        // A new legend is applied when the field is left or Enter is pressed: it can change the part's width.
        designerForm.addEventListener('change',event=>{
            const input=event.target.closest('input[data-designer-caption]');if(!input)return;
            const key=input.dataset.designerCaption,result=EquipmentDesigner.relabelBlock(designerDraft,key,input.value);
            if(result.error){noticeDesigner('Não há espaço na frente para esta legenda. Use um texto mais curto ou libere espaço.','error');input.value=designerShape().blocks.find(block=>block.key===key)?.caption||'';return;}
            designerFocusBlock=null;designerCommit(result.design);
        });
        designerForm.addEventListener('keydown',event=>{if(event.key==='Enter'&&event.target.matches('input[data-designer-caption]')){event.preventDefault();event.target.dispatchEvent(new Event('change',{bubbles:true}));}});
        designerForm.addEventListener('focusout',event=>{if(event.target.matches('input[type="text"]')){designerTyping=false;}});

        // Top bar, canvas tools and shortcuts.
        const goToDesignerPhase=phase=>{designerPhase=Math.max(0,Math.min(FINISH_PHASE,phase));designerView=null;designerSelected=null;designerNotice=null;renderDesignerPanels();scheduleDesignerPreview();};
        designerDialog.querySelectorAll('[data-designer-step]').forEach(button=>button.addEventListener('click',()=>goToDesignerPhase(Number(button.dataset.designerStep))));
        $designer('[data-designer-back]').addEventListener('click',()=>goToDesignerPhase(designerPhase-1));
        $designer('[data-designer-next]').addEventListener('click',()=>goToDesignerPhase(designerPhase+1));
        designerDialog.querySelectorAll('[data-designer-view]').forEach(button=>button.addEventListener('click',()=>{designerView=button.dataset.designerView;scheduleDesignerPreview();updateDesignerChrome();}));
        designerDialog.querySelectorAll('[data-designer-zoom]').forEach(button=>button.addEventListener('click',()=>{
            const step=Number(button.dataset.designerZoom);designerZoom=step?Math.max(.5,Math.min(4,designerZoom*(step>0?1.25:.8))):1;
            renderDesignerPreview();
        }));
        $designer('[data-designer-undo]').addEventListener('click',()=>designerTravel(designerHistory,designerFuture));
        $designer('[data-designer-redo]').addEventListener('click',()=>designerTravel(designerFuture,designerHistory));
        $designer('[data-designer-arrange]').addEventListener('click',()=>{designerCommit({...designerDraft,layout:{}});noticeDesigner('Peças reorganizadas automaticamente.');});
        // Listen on the document: a re-render can drop focus to the body while the dialog stays open.
        document.addEventListener('keydown',event=>{
            if(!designerDialog.open||event.defaultPrevented||(event.target!==document.body&&!designerDialog.contains(event.target)))return;
            if(event.target.matches('input[type="text"]'))return;
            const mod=event.ctrlKey||event.metaKey,key=event.key.toLowerCase();
            if(mod&&key==='z'){event.preventDefault();if(event.shiftKey)designerTravel(designerFuture,designerHistory);else designerTravel(designerHistory,designerFuture);}
            else if(mod&&key==='y'){event.preventDefault();designerTravel(designerFuture,designerHistory);}
        });
        const designerDirty=()=>designerDraft&&JSON.stringify(designerDraft)!==designerInitial;
        // Closing with changes asks first; Escape and Cancelar never discard silently.
        async function closeDesigner(){
            if(designerDirty()){
                const discard=await showAppDialog({title:'Descartar alterações?',message:'As mudanças neste equipamento não foram salvas.',acceptLabel:'Descartar',cancelLabel:'Continuar editando',requireChoice:true});
                if(!discard)return;
            }
            designerDialog.close();
        }
        designerDialog.addEventListener('cancel',event=>{event.preventDefault();if(!designerDrag)closeDesigner();});
        $designer('[data-designer-close]').addEventListener('click',closeDesigner);
        $designer('[data-designer-cancel]').addEventListener('click',closeDesigner);
        designerDialog.addEventListener('close',()=>{clearTimeout(noticeDesigner.timer);cancelAnimationFrame(designerPreviewFrame);designerPreviewFrame=0;designerInner.replaceChildren();designerDraft=null;});
        window.addEventListener('resize',()=>{if(designerDialog.open)scheduleDesignerPreview();});
        $designer('[data-designer-duplicate]').addEventListener('click',()=>{
            designerCommit({...designerDraft,id:'',name:cleanCopyName(designerDraft.name)});designerDraft.id='';
            $designer('#equipment-designer-title').textContent='Novo equipamento';
            $designer('[data-designer-delete]').hidden=true;$designer('[data-designer-duplicate]').hidden=true;
            noticeDesigner('Cópia criada. Salve para guardá-la como um novo modelo.');updateDesignerChrome();
        });
        const cleanCopyName=name=>(name.length>25?name.slice(0,25):name)+' (cópia)';
        // Saving keeps the model; units of it already in the project can take the new version.
        $designer('[data-designer-save]').addEventListener('click',async()=>{
            if(EquipmentDesigner.validate(designerDraft).length)return;
            const isNew=!designerDraft.id||!designLibrary.has(designerDraft.id);
            if(isNew&&designLibrary.size>=EquipmentDesigner.LIBRARY_LIMIT){noticeDesigner(`A biblioteca guarda até ${EquipmentDesigner.LIBRARY_LIMIT} equipamentos. Exclua um para criar outro.`,'error');return;}
            const design=EquipmentDesigner.normalize({...designerDraft,id:designerDraft.id||EquipmentDesigner.newId()});
            designLibrary.set(design.id,design);
            if(!EquipmentDesigner.writeLibrary(designStorage,[...designLibrary.values()]))noticeDesigner('Não foi possível salvar a biblioteca neste navegador. O modelo fica disponível até fechar a página.','error');
            designerInitial=JSON.stringify(designerDraft);designerDialog.close();
            if(selectedSetupCategory!==null)selectSetupCategory(null);
            renderDesignCatalog();
            const tile=designGrid.querySelector(`[data-template="design:${design.id}"]`);tile?.scrollIntoView({block:'nearest',inline:'nearest'});
            tile?.classList.add('is-new');setTimeout(()=>tile?.classList.remove('is-new'),1600);
            const placed=Object.values(appState.project.devices).filter(dev=>dev.design?.id===design.id);
            if(!isNew&&placed.length){
                const update=await showAppDialog({title:'Atualizar aparelhos no projeto?',message:placed.length===1?'Há 1 aparelho deste modelo no projeto. Atualizá-lo com a nova versão? As conexões que continuarem existindo são mantidas.':`Há ${placed.length} aparelhos deste modelo no projeto. Atualizá-los com a nova versão? As conexões que continuarem existindo são mantidas.`,acceptLabel:'Atualizar',cancelLabel:'Manter como estão',requireChoice:true});
                if(update){
                    const snapshot=projectCapture();
                    snapshot.devices.forEach(record=>{if(record.design?.id===design.id)record.design=JSON.parse(JSON.stringify(design));});
                    await restoreLocalProject(snapshot,null);
                }
            }
        });
        $designer('[data-designer-delete]').addEventListener('click',async()=>{
            const design=designLibrary.get(designerDraft.id);if(!design)return;
            const accepted=await showAppDialog({title:`Excluir ${designDisplayName(design)}?`,message:'O modelo sai da biblioteca. Aparelhos já colocados em projetos continuam funcionando.',acceptLabel:'Excluir',requireChoice:true});
            if(!accepted)return;
            designLibrary.delete(design.id);EquipmentDesigner.writeLibrary(designStorage,[...designLibrary.values()]);
            designerInitial=JSON.stringify(designerDraft);designerDialog.close();renderDesignCatalog();
        });
        function openEquipmentDesigner(design=null){
            designerDraft=EquipmentDesigner.normalize(design||EquipmentDesigner.defaults('integrated'));
            designerInitial=JSON.stringify(designerDraft);
            designerPhase=design?BUILD_PHASE:0;designerView=null;designerSelected=null;designerNotice=null;designerZoom=1;designerHistory=[];designerFuture=[];designerTyping=false;
            $designer('#equipment-designer-title').textContent=design?`Editar ${designDisplayName(design)}`:'Novo equipamento';
            $designer('[data-designer-delete]').hidden=!design;$designer('[data-designer-duplicate]').hidden=!design;
            renderDesignerPanels();
            designerDialog.showModal();
            renderDesignerPreview();
            $designer(`[data-designer-step="${designerPhase}"]`).focus();
        }

        // Spec sheet: a catalogue card with a picture of the unit, its specifications, connections and finish.
        const designSheetDialog=document.createElement('dialog');designSheetDialog.className='app-confirm-dialog design-sheet-dialog';
        designSheetDialog.setAttribute('aria-labelledby','design-sheet-title');
        document.body.appendChild(designSheetDialog);
        function designSheetRows(design){
            const spec=EquipmentDesigner.BASES[design.base],specs=design.specs,rows=[['Dimensões',`${design.width} × ${design.height} mm`]];
            const character=EquipmentDesigner.CHARACTERS[specs.character];if(character)rows.push(['Caráter',character.label]);
            const amp=EquipmentDesigner.ampSpec(design);
            if(amp){rows.push(['Potência',Object.entries(amp.powerByOhms).sort((a,b)=>b[0]-a[0]).map(([ohms,watts])=>`${watts} W / ${ohms} Ω`).join(' · ')]);rows.push(['Carga mínima',`${amp.minOhms} Ω`]);}
            const phones=EquipmentDesigner.phonesSpec(design);if(phones)rows.push(['Saída de fones',`${String(phones.voltsRms).replace('.',',')} V RMS · ${phones.outputOhms} Ω`]);
            if(Number.isFinite(specs.activeWatts))rows.push(['Amplificador interno',`${specs.activeWatts} W`]);
            if(Number.isFinite(specs.crossover))rows.push(['Corte do subwoofer',`${specs.crossover} Hz`]);
            if(Number.isFinite(specs.ohms))rows.push(['Impedância',`${specs.ohms} Ω`],['Potência suportada',`${specs.speakerWatts} W`]);
            if(Number.isFinite(specs.bass)){
                const db=value=>`${value>0?'+':''}${String(value).replace('.',',')} dB`;
                rows.push(['Assinatura',`Graves ${db(specs.bass)} · Médios ${db(specs.mid)} · Agudos ${db(specs.treble)}`]);
                rows.push(['Extensão de graves',specs.cutoff?`${specs.cutoff} Hz`:'Plena']);
            }
            if(spec.kind==='speaker')rows.push(['Alto-falantes',design.drivers===1?'1 via':`${design.drivers} vias`]);
            return rows;
        }
        function designSheetFinish(design){
            const spec=EquipmentDesigner.BASES[design.base],rows=[['Acabamento',EquipmentDesigner.materialsFor(design.base)[design.material].label]];
            if(design.colors.paint)rows.push(['Pintura',EquipmentDesigner.PAINT_COLORS[design.colors.paint].label]);
            if(design.controls.some(key=>spec.controls[key].knob))rows.push(['Knobs',EquipmentDesigner.KNOB_STYLES[design.knob]]);
            if(design.controls.some(key=>spec.controls[key].button))rows.push(['Teclas',EquipmentDesigner.BUTTON_STYLES[design.button]]);
            if(spec.kind==='rack'){
                rows.push(['Chave de energia',EquipmentDesigner.POWER_STYLES[design.power]]);
                if(design.screen.kind!=='none')rows.push(['Mostrador',`${EquipmentDesigner.SCREEN_KINDS[design.screen.kind]} · ${EquipmentDesigner.SCREEN_COLORS[design.screen.color]}`]);
                if(design.tubes)rows.push(['Válvulas','Janela com 4 válvulas']);
            }else rows.push(['Tela frontal',EquipmentDesigner.GRILLES[design.grille]]);
            rows.push(['Marca',`${EquipmentDesigner.LOGO_FONTS[design.logo.font]} · ${EquipmentDesigner.LOGO_STYLES[design.logo.style]}`]);
            return rows;
        }
        function openDesignSheet(design){
            design=EquipmentDesigner.normalize(design);
            const spec=EquipmentDesigner.BASES[design.base],name=designDisplayName(design)||design.name;
            const list=rows=>`<dl>${rows.map(([label,value])=>`<div><dt>${escapeHtml(label)}</dt><dd>${escapeHtml(value)}</dd></div>`).join('')}</dl>`;
            const controls=EquipmentDesigner.blockList(design).filter(block=>block.kind==='control').map(block=>block.caption);
            const ports=design.ports.map(key=>spec.ports[key].label);
            designSheetDialog.innerHTML=`<article class="design-sheet">
                <header class="design-sheet-head"><div><span class="app-confirm-kicker">Ficha técnica</span><h2 id="design-sheet-title" translate="no">${escapeHtml(name)}</h2><p>${escapeHtml(spec.label)}</p></div>
                    <div class="design-sheet-actions"><button type="button" data-sheet-print>Imprimir</button><button type="button" class="is-primary" data-sheet-close>Fechar</button></div></header>
                <figure class="design-sheet-photo equipment-preview-world" aria-label="Foto do equipamento"><div class="design-sheet-stage"></div></figure>
                <div class="design-sheet-columns">
                    <section><h3>Especificações</h3>${list(designSheetRows(design))}</section>
                    <section><h3>Controles</h3><ul translate="no">${controls.map(text=>`<li>${escapeHtml(text)}</li>`).join('')||'<li>—</li>'}</ul><h3>Conexões</h3><ul>${ports.map(text=>`<li>${escapeHtml(text)}</li>`).join('')}</ul></section>
                    <section><h3>Acabamento</h3>${list(designSheetFinish(design))}</section>
                </div>
                <p class="design-sheet-note">Valores usados na simulação do Audio Lab.</p>
            </article>`;
            const preview=createDevice(spec.type,0,0,null,true,design);
            if(preview){
                const el=preview.el,stage=designSheetDialog.querySelector('.design-sheet-stage'),shape=EquipmentDesigner.layout(design);
                el.classList.remove('catalog-placement-preview');el.querySelector('.catalog-placement-label')?.remove();
                el.hidden=false;Object.assign(el.style,{left:'0',top:'0',position:'absolute',transform:'none'});
                const scale=Math.min(1.1,620/shape.widthPx,(spec.kind==='speaker'?300:190)/shape.heightPx);
                Object.assign(stage.style,{width:shape.widthPx*scale+'px',height:shape.heightPx*scale+12+'px'});
                const inner=document.createElement('div');inner.className='design-sheet-inner';Object.assign(inner.style,{width:shape.widthPx+'px',height:shape.heightPx+'px',transform:`scale(${scale.toFixed(4)})`});
                inner.appendChild(el);stage.appendChild(inner);
            }
            AudioSystemLanguage.translateTree?.(designSheetDialog);
            if(!designSheetDialog.open)designSheetDialog.showModal();
            designSheetDialog.querySelector('[data-sheet-close]').focus();
        }
        designSheetDialog.addEventListener('click',event=>{
            if(event.target.closest('[data-sheet-close]')||event.target===designSheetDialog){designSheetDialog.close();return;}
            if(event.target.closest('[data-sheet-print]')){document.body.classList.add('is-printing-design-sheet');window.print();}
        });
        window.addEventListener('afterprint',()=>document.body.classList.remove('is-printing-design-sheet'));
        designSheetDialog.addEventListener('close',()=>{designSheetDialog.replaceChildren();document.body.classList.remove('is-printing-design-sheet');});
        $designer('[data-designer-sheet]').addEventListener('click',()=>openDesignSheet(designerDraft));
        inspectorContent.addEventListener('click',event=>{
            if(!event.target.closest('[data-design-sheet]'))return;
            const dev=appState.project.devices[appState.interface.selectedDeviceId];if(dev?.design)openDesignSheet(dev.design);
        });
