/* Designed equipment: a user design re-arranges a real base unit's controls and connections. */
        // The base unit keeps its audio graph, state and bindings. The design moves the parts it fits
        // into a new front, restyles them and hides the rest, so the signal rules stay those of the base.
        let designStorage=null;try{designStorage=localStorage;}catch{}
        const designLibrary=new Map(EquipmentDesigner.readLibrary(designStorage).map(design=>[design.id,design]));
        const designDisplayName=design=>[design.brand,design.name].filter(Boolean).join(' ');
        const deviceDisplayName=dev=>dev.design?designDisplayName(dev.design):EquipmentBrands.name(dev.type,DEVICE_NAMES[dev.type]||dev.type);
        // Resolves a catalogue template ("design:<id>") or an explicit design into the base type.
        function resolveDesignedType(type,design){
            if(typeof type==='string'&&type.startsWith('design:')){design=designLibrary.get(type.slice(7));if(!design)return null;}
            if(!design)return {type,design:null};
            design=EquipmentDesigner.normalize(design);
            return {type:EquipmentDesigner.BASES[design.base].type,design};
        }
        function rememberDesign(design){
            const normalized=EquipmentDesigner.normalize(design);
            if(!normalized.id||designLibrary.has(normalized.id)||designLibrary.size>=EquipmentDesigner.LIBRARY_LIMIT)return;
            designLibrary.set(normalized.id,normalized);EquipmentDesigner.writeLibrary(designStorage,[...designLibrary.values()]);
            renderDesignCatalog();
        }
        const designVuTicks=[-48,-24,0,24,48].map(angle=>{const r=Math.PI*(angle-90)/180,x=50+Math.cos(r)*40,y=58+Math.sin(r)*40,x2=50+Math.cos(r)*35,y2=58+Math.sin(r)*35;return `<line x1="${x.toFixed(1)}" y1="${y.toFixed(1)}" x2="${x2.toFixed(1)}" y2="${y2.toFixed(1)}"/>`;}).join('');
        const designVuFace=(text,needles)=>`<svg viewBox="0 0 100 64" aria-hidden="true"><path class="designed-vu-arc" d="M15.4 38A40 40 0 0 1 84.6 38"/><path class="designed-vu-red" d="M72.7 25.5A40 40 0 0 1 84.6 38"/><g class="designed-vu-ticks">${designVuTicks}</g><text x="50" y="46">${text}</text>${needles.map(index=>`<line class="designed-vu-needle${needles.length>1&&index?' is-second':''}" data-designed-needle="${index}" x1="50" y1="58" x2="50" y2="16" transform="rotate(-48 50 58)"/>`).join('')}<circle cx="50" cy="58" r="3.2"/></svg>`;
        // Generic screens read the unit's level meters: needle meters and LED ladders in several layouts.
        function designedScreenMarkup(kind){
            if(kind==='vu')return ['L','R'].map((channel,index)=>designVuFace(`VU ${channel}`,[index])).join('');
            if(kind==='vuSingle')return designVuFace('L · R',[0,1]);
            const segments=kind==='ledDots'?10:12;
            return ['L','R'].map((channel,index)=>`<div class="designed-led-row" data-designed-led="${index}"><b>${channel}</b>${'<i></i>'.repeat(segments)}</div>`).join('');
        }
        function* designTextNodes(node){
            const walker=document.createTreeWalker(node,NodeFilter.SHOW_TEXT,{acceptNode:text=>text.textContent.trim()?NodeFilter.FILTER_ACCEPT:NodeFilter.FILTER_REJECT});
            while(walker.nextNode())yield walker.currentNode;
        }
        function applyEquipmentDesign(el,design){
            const spec=EquipmentDesigner.BASES[design.base],shape=EquipmentDesigner.layout(design);
            const material=EquipmentDesigner.materialsFor(design.base)[design.material];
            el.classList.add('designed-device','designed-'+spec.kind);
            const paint=EquipmentDesigner.PAINT_COLORS[design.colors.paint],ink=EquipmentDesigner.INK_COLORS[design.colors.ink],ring=EquipmentDesigner.RING_COLORS[design.colors.ring];
            Object.assign(el.dataset,{designButton:design.button,designPower:spec.kind==='rack'?design.power:'power',design:design.id||'draft',designBase:design.base,designMaterial:design.material,designTone:paint?.tone||material.tone,screenColor:design.screen.color,designGrille:design.grille,
                logoFont:design.logo.font,logoStyle:design.logo.style,designBacklight:design.lighting.backlight?'on':'off',designFeet:design.hardware.feet});
            // Palette colours: paint over the finish's texture, printing ink and the knobs' ring.
            if(paint){el.dataset.designPaint=design.colors.paint;el.style.setProperty('--designed-paint',paint.hex);}
            if(ink){el.dataset.designInk=design.colors.ink;el.style.setProperty('--designed-ink-color',ink.hex);}
            if(ring){el.dataset.designRing=design.colors.ring;el.style.setProperty('--designed-ring',ring.hex);}
            // Hardware.layout pins the base chassis size inline; the design replaces it there.
            for(const [name,value] of [['width',shape.widthPx],['height',shape.heightPx]]){
                el.style.setProperty('--designed-'+name,value+'px');el.style.setProperty('--chassis-'+name,value+'px');
                for(const property of [name,'min-'+name,'max-'+name])el.style.setProperty(property,value+'px','important');
            }
            const kept=':is(.lighting-incident-overlay,.contact-shadow,.display-halo,.display-spill)';
            const originals=[...el.children].filter(child=>!child.matches(kept));
            const face=document.createElement('section');face.className='designed-face';
            const make=(className,tag='div')=>{const node=document.createElement(tag);node.className=className;return node;};
            const caption=text=>{const node=make('designed-caption','span');node.textContent=text;return node;};
            const sized=(node,width,height)=>{
                node.dataset.controlWidth=String(width);node.dataset.controlHeight=String(height);
                for(const [name,value] of [['width',width],['height',height]])for(const property of [name,'min-'+name,'max-'+name])node.style.setProperty(property,value+'px','important');
            };
            // Each part is a block at the position the layout gave it; blocks never overlap.
            const blockNode=(block,content)=>{
                const node=make('designed-block designed-block-'+block.kind);node.dataset.block=block.key;
                Object.assign(node.style,{left:block.x+'px',top:block.y+'px',width:block.w+'px',height:block.h+'px'});
                node.append(...content);face.appendChild(node);return node;
            };
            // Wood side panels, rack handles and visible screws frame the front.
            const sides=EquipmentDesigner.RACK_MATERIALS[design.material]?.sides;
            if(spec.kind==='rack'&&sides){const node=make('designed-sides');node.dataset.sides=sides;node.setAttribute('aria-hidden','true');node.append(make('designed-side is-left','i'),make('designed-side is-right','i'));face.appendChild(node);}
            if(spec.kind==='rack'&&design.hardware.handles){
                const inset=sides?18:0;
                for(const side of ['left','right']){const handle=make(`designed-rack-handle is-${side}`,'i');handle.style[side]=inset+'px';handle.setAttribute('aria-hidden','true');face.appendChild(handle);}
            }
            if(design.hardware.screws){
                const inset=spec.kind==='rack'&&sides?18:0,handles=spec.kind==='rack'&&design.hardware.handles;
                const xs=handles?[inset+7-2.5,shape.widthPx-inset-7-2.5]:[5,shape.widthPx-10],ys=[5,shape.heightPx-10];
                for(const x of xs)for(const y of ys){const screw=make('designed-screw','i');Object.assign(screw.style,{left:x+'px',top:y+'px'});screw.setAttribute('aria-hidden','true');face.appendChild(screw);}
            }
            // Decoration sits behind the parts: recessed panels, grooves, printed lines and free text.
            if(design.decor.length){
                const decor=make('designed-decor');decor.setAttribute('aria-hidden','true');
                for(const item of design.decor){
                    const node=make(`designed-decor-item is-${item.kind}${item.vertical?' is-vertical':''}`);node.dataset.decor=item.id;
                    Object.assign(node.style,{left:item.x+'px',top:item.y+'px',width:item.w+'px',height:item.h+'px'});
                    if(item.kind==='text'){node.textContent=item.text;node.dataset.size=item.size;node.setAttribute('translate','no');}
                    decor.appendChild(node);
                }
                face.appendChild(decor);
            }
            // Every element of each control, indexed before any of them moves into the new front.
            const controlNodes=new Map(Object.entries(spec.controls).map(([key,control])=>[key,[...el.querySelectorAll(control.selector)].map((node,index)=>({node,index:node.dataset.integratedSource!==undefined?Number(node.dataset.integratedSource):index}))]));
            for(const block of shape.blocks){
                if(block.kind==='control'){
                    // The real elements move, keeping their bindings; the design sets their model, style and size.
                    // Only the fitted elements move; input keys for inputs the design leaves out stay hidden with the base.
                    const control=spec.controls[block.control];
                    const nodes=controlNodes.get(block.control).filter(item=>block.elements.includes(item.index)).map(item=>item.node);
                    if(!nodes.length)continue;
                    const parts=make('designed-control-parts');
                    nodes.forEach(node=>{
                        if(control.knob)node.dataset.interfaceKnob=block.style;
                        else if(!control.tray){node.dataset.buttonModel=EquipmentDesigner.BUTTON_HARDWARE[block.style]||block.style;node.dataset.designButton=block.style;}
                        // A fixed-shape part keeps its own drawing at natural size, scaled with the part.
                        if(block.part.box){
                            const holder=make('designed-box'),scaler=make('designed-screen-scale');
                            Object.assign(holder.style,{width:block.part.w+'px',height:block.part.h+'px'});
                            Object.assign(scaler.style,{width:block.part.box.w+'px',height:block.part.box.h+'px',transform:`scale(${block.part.box.scale})`});
                            sized(node,block.part.box.w,block.part.box.h);scaler.appendChild(node);holder.appendChild(scaler);parts.appendChild(holder);return;
                        }
                        sized(node,block.part.w,block.part.h);parts.appendChild(node);
                    });
                    const node=blockNode(block,[parts,caption(block.caption)]);node.dataset.control=block.control;if(block.style)node.dataset.partStyle=block.style;
                    // An LED ring around a knob shows its position with lit dots.
                    if(control.knob&&design.lighting.rings.includes(block.key)){
                        const size=block.part.w+2*block.part.ring,svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
                        svg.classList.add('designed-led-ring');svg.setAttribute('viewBox','0 0 100 100');svg.setAttribute('aria-hidden','true');
                        Object.assign(svg.style,{width:size+'px',height:size+'px'});
                        svg.innerHTML=Array.from({length:15},(_,index)=>{const angle=(-135+index*270/14)*Math.PI/180;return `<circle cx="${(50+Math.sin(angle)*46).toFixed(2)}" cy="${(50-Math.cos(angle)*46).toFixed(2)}" r="3.4"/>`;}).join('');
                        parts.appendChild(svg);parts.classList.add('has-led-ring');
                    }
                    // A key that shows its own legend needs no caption under it; round keys and levers keep it.
                    if(control.button&&!EquipmentDesigner.BUTTON_SHAPES[block.style]&&nodes.every(item=>item.textContent.trim())){
                        node.classList.add('has-own-label');
                        // A renamed key shows the new legend on the key itself.
                        if(block.caption!==block.natural)nodes.forEach(item=>{const texts=[...designTextNodes(item)];texts.forEach((text,index)=>{text.textContent=index?'':block.caption;});item.setAttribute('translate','no');});
                    }else if(block.caption!==block.natural)node.setAttribute('translate','no');
                }else if(block.kind==='port'){
                    const group=spec.ports[block.port],sockets=group.nodes.map(node=>el.querySelector(`.port[data-node="${node}"]`)).filter(Boolean);
                    if(!sockets.length)continue;
                    const row=make('designed-port-row');
                    sockets.forEach(socket=>{const cell=make('designed-port','span');cell.appendChild(socket);if(socket.dataset.channel){const mark=make('designed-port-channel','small');mark.textContent=socket.dataset.channel;cell.appendChild(mark);}row.appendChild(cell);});
                    const node=blockNode(block,[row,caption(block.caption)]);node.dataset.portGroup=block.port;node.title=group.label;if(block.caption!==block.natural)node.setAttribute('translate','no');
                }else if(block.kind==='power'){
                    const power=el.querySelector('.power-control-panel');if(!power)continue;
                    const button=power.querySelector('.power-btn');if(button){sized(button,block.switch.w,block.switch.h);if(button.dataset.rockerAxis)button.dataset.rockerAxis=design.power==='powerHorizontal'?'horizontal':'vertical';}
                    power.classList.add('designed-power');blockNode(block,[power]);
                }else if(block.kind==='nameplate'){
                    const brand=make('designed-brand','strong');brand.textContent=design.brand;const model=make('designed-model','span');model.textContent=design.name;
                    blockNode(block,[brand,model]).setAttribute('translate','no');
                }else if(block.kind==='tubes'){
                    // A window of valves: the filaments glow first, then the plates warm (styles/equipment/designed.css).
                    const window=make('designed-tubes');window.setAttribute('aria-hidden','true');
                    for(let index=0;index<4;index++){const tube=make('designed-tube','span');tube.innerHTML='<i class="designed-tube-plate"></i><i class="designed-tube-ember"></i><i class="designed-tube-glow"></i>';window.appendChild(tube);}
                    const scaler=make('designed-screen-scale');Object.assign(scaler.style,{width:block.screen.w+'px',height:block.screen.h+'px',transform:`scale(${block.screen.scale})`});
                    scaler.appendChild(window);blockNode(block,[scaler]).classList.add('is-scaled');
                }else if(block.kind==='screen'){
                    let screen=null;
                    if(design.screen.kind==='readout'){screen=el.querySelector(spec.readout);screen?.classList.add('designed-screen','designed-readout');}
                    else{screen=make(`designed-screen designed-${design.screen.kind}`);screen.innerHTML=designedScreenMarkup(design.screen.kind);screen.setAttribute('aria-hidden','true');}
                    if(!screen)continue;
                    // A screen is drawn at its natural size and scaled with the part.
                    const scaler=make('designed-screen-scale');
                    Object.assign(scaler.style,{width:block.screen.w+'px',height:block.screen.h+'px',transform:`scale(${block.screen.scale})`});
                    screen.style.setProperty('width',block.screen.w+'px','important');screen.style.setProperty('height',block.screen.h+'px','important');
                    scaler.appendChild(screen);blockNode(block,[scaler]).classList.add('is-scaled');
                }
            }
            if(spec.kind==='speaker'){
                // The baffle fills the cabinet above the nameplate and the connection panel.
                const baffle=make('designed-baffle'),drivers=make('designed-drivers'),plateTop=shape.panelTop-34;
                baffle.style.height=Math.max(40,plateTop-18)+'px';
                EquipmentDesigner.driverKinds(design).forEach(kind=>{const driver=make(`designed-driver designed-driver-${kind}`,'span');driver.setAttribute('aria-hidden','true');drivers.appendChild(driver);});
                baffle.appendChild(drivers);
                if(design.grille!=='none'){const grille=make('designed-grille','span');grille.setAttribute('aria-hidden','true');baffle.appendChild(grille);}
                const plate=make('designed-nameplate designed-speaker-plate');plate.setAttribute('translate','no');plate.style.top=plateTop+'px';
                const brand=make('designed-brand','strong');brand.textContent=design.brand;const model=make('designed-model','span');model.textContent=design.name;plate.append(brand,model);
                const panel=make('designed-panel');Object.assign(panel.style,{top:shape.panelTop+'px'});
                face.prepend(baffle,plate,panel);
            }
            // The mechanism (reels and head, or platter, arm and lid) moves whole above the panel.
            if(shape.deck){
                const deck=make('designed-deck'),scaler=make('designed-screen-scale');
                Object.assign(deck.style,{left:shape.deck.x+'px',top:shape.deck.y+'px',width:shape.deck.w+'px',height:shape.deck.h+'px'});
                Object.assign(scaler.style,{width:spec.deck.w+'px',height:spec.deck.h+'px',transform:`scale(${shape.deck.scale})`});
                scaler.append(...el.querySelectorAll(spec.deck.selector));deck.appendChild(scaler);face.prepend(deck);
            }
            // A part's own LED colour (screens, keys with LEDs, rings and the power light).
            for(const [key,color] of Object.entries(design.lighting.leds))face.querySelector(`.designed-block[data-block="${CSS.escape(key)}"]`)?.setAttribute('data-screen-color',color);
            // Feet under the unit (in the studio the stacking supports take this style).
            const feet=make('designed-feet');feet.setAttribute('aria-hidden','true');feet.append(make('designed-foot','i'),make('designed-foot','i'));face.appendChild(feet);
            originals.forEach(child=>child.classList.add('designed-original'));
            el.prepend(face);
        }
        function labelDesignedDevice(el,design){
            el.setAttribute('aria-label',designDisplayName(design));
            el.dataset.brand=design.brand;el.dataset.model=design.name;
            el.querySelector(':scope > .equipment-brand-badge')?.setAttribute('hidden','');
        }
        // Generic VU and LED screens read the same level meters every unit already has.
        function updateDesignedScreens(now){
            for(const dev of Object.values(appState.project.devices)){
                if(dev.design?.lighting.rings.length)updateDesignedRings(dev);
                const kind=dev.design?.screen.kind;
                if(!kind||kind==='none'||kind==='readout')continue;
                const levels=dev.powered&&dev.meters?.visible!==false?dev.meters?.levels||[0,0]:[0,0];
                const fraction=index=>Math.max(0,Math.min(1,(audioDb(levels[index]||0)+48)/48));
                if(kind==='vu'||kind==='vuSingle')dev.el.querySelectorAll('[data-designed-needle]').forEach(needle=>{
                    const angle=dampedNeedle(needle,-48+fraction(Number(needle.dataset.designedNeedle))*96,now,-48);
                    setAttributeIfChanged(needle,'transform',`rotate(${angle.toFixed(2)} 50 58)`);
                });
                else dev.el.querySelectorAll('[data-designed-led]').forEach(row=>{
                    const lit=String(Math.round(fraction(Number(row.dataset.designedLed))*row.querySelectorAll('i').length));
                    if(row.dataset.lit===lit)return;row.dataset.lit=lit;
                    [...row.querySelectorAll('i')].forEach((segment,index)=>segment.classList.toggle('is-lit',index<Number(lit)));
                });
            }
        }
        // LED rings follow their knob's value; unlit while the unit is off.
        function updateDesignedRings(dev){
            dev.el.querySelectorAll('.has-led-ring').forEach(parts=>{
                const knob=parts.querySelector('[aria-valuenow]'),min=Number(knob?.getAttribute('aria-valuemin')),max=Number(knob?.getAttribute('aria-valuemax')),value=Number(knob?.getAttribute('aria-valuenow'));
                const dots=parts.querySelectorAll('.designed-led-ring circle'),fraction=Number.isFinite(value)&&max>min?(value-min)/(max-min):0;
                const lit=String(dev.powered?Math.round(fraction*(dots.length-1))+1:0);
                if(parts.dataset.lit===lit)return;parts.dataset.lit=lit;
                dots.forEach((dot,index)=>dot.classList.toggle('is-lit',index<Number(lit)));
            });
        }
