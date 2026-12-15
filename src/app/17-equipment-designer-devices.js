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
        function designedScreenMarkup(kind){
            if(kind==='vu')return ['L','R'].map((channel,index)=>`<svg viewBox="0 0 100 64" aria-hidden="true"><path class="designed-vu-arc" d="M15.4 38A40 40 0 0 1 84.6 38"/><path class="designed-vu-red" d="M72.7 25.5A40 40 0 0 1 84.6 38"/><g class="designed-vu-ticks">${designVuTicks}</g><text x="50" y="46">VU ${channel}</text><line class="designed-vu-needle" data-designed-needle="${index}" x1="50" y1="58" x2="50" y2="16" transform="rotate(-48 50 58)"/><circle cx="50" cy="58" r="3.2"/></svg>`).join('');
            return ['L','R'].map((channel,index)=>`<div class="designed-led-row" data-designed-led="${index}"><b>${channel}</b>${'<i></i>'.repeat(12)}</div>`).join('');
        }
        function applyEquipmentDesign(el,design){
            const spec=EquipmentDesigner.BASES[design.base],shape=EquipmentDesigner.layout(design);
            const material=EquipmentDesigner.materialsFor(design.base)[design.material];
            el.classList.add('designed-device','designed-'+spec.kind);
            Object.assign(el.dataset,{designButton:design.button,designPower:spec.kind==='rack'?design.power:'power',design:design.id||'draft',designBase:design.base,designMaterial:design.material,designTone:material.tone,screenColor:design.screen.color,designGrille:design.grille});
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
            for(const block of shape.blocks){
                if(block.kind==='control'){
                    // The real elements move, keeping their bindings; the design sets their model and size.
                    const control=spec.controls[block.control];
                    // Only the fitted elements move; input keys for inputs the design leaves out stay hidden with the base.
                    const nodes=[...el.querySelectorAll(control.selector)].filter(node=>!face.contains(node)).filter((node,index)=>block.elements.includes(node.dataset.integratedSource!==undefined?Number(node.dataset.integratedSource):index));
                    if(!nodes.length)continue;
                    const parts=make('designed-control-parts');
                    nodes.forEach(node=>{
                        if(control.knob)node.dataset.interfaceKnob=design.knob;
                        else if(!control.tray)node.dataset.buttonModel=design.button;
                        sized(node,block.part.w,block.part.h);parts.appendChild(node);
                    });
                    blockNode(block,[parts,caption(control.short||control.label)]).dataset.control=block.control;
                }else if(block.kind==='port'){
                    const group=spec.ports[block.port],sockets=group.nodes.map(node=>el.querySelector(`.port[data-node="${node}"]`)).filter(Boolean);
                    if(!sockets.length)continue;
                    const row=make('designed-port-row');
                    sockets.forEach(socket=>{const cell=make('designed-port','span');cell.appendChild(socket);if(socket.dataset.channel){const mark=make('designed-port-channel','small');mark.textContent=socket.dataset.channel;cell.appendChild(mark);}row.appendChild(cell);});
                    const node=blockNode(block,[row,caption(group.short||group.label)]);node.dataset.portGroup=block.port;node.title=group.label;
                }else if(block.kind==='power'){
                    const power=el.querySelector('.power-control-panel');if(!power)continue;
                    const button=power.querySelector('.power-btn');if(button)sized(button,block.switch.w,block.switch.h);
                    power.classList.add('designed-power');blockNode(block,[power]);
                }else if(block.kind==='nameplate'){
                    const brand=make('designed-brand','strong');brand.textContent=design.brand;const model=make('designed-model','span');model.textContent=design.name;
                    blockNode(block,[brand,model]).setAttribute('translate','no');
                }else if(block.kind==='screen'){
                    let screen=null;
                    if(design.screen.kind==='readout'){screen=el.querySelector(spec.readout);screen?.classList.add('designed-screen','designed-readout');}
                    else{screen=make(`designed-screen designed-${design.screen.kind}`);screen.innerHTML=designedScreenMarkup(design.screen.kind);screen.setAttribute('aria-hidden','true');}
                    if(screen)blockNode(block,[screen]);
                }
            }
            if(spec.kind==='speaker'){
                // The baffle fills the cabinet above the nameplate and the connection panel.
                const baffle=make('designed-baffle'),drivers=make('designed-drivers'),plateTop=shape.panelTop-34;
                baffle.style.height=Math.max(40,plateTop-18)+'px';
                const kinds=design.drivers===1?['full']:design.drivers===2?['tweeter','woofer']:['tweeter','mid','woofer'];
                kinds.forEach(kind=>{const driver=make(`designed-driver designed-driver-${kind}`,'span');driver.setAttribute('aria-hidden','true');drivers.appendChild(driver);});
                baffle.appendChild(drivers);
                if(design.grille!=='none'){const grille=make('designed-grille','span');grille.setAttribute('aria-hidden','true');baffle.appendChild(grille);}
                const plate=make('designed-nameplate designed-speaker-plate');plate.setAttribute('translate','no');plate.style.top=plateTop+'px';
                const brand=make('designed-brand','strong');brand.textContent=design.brand;const model=make('designed-model','span');model.textContent=design.name;plate.append(brand,model);
                const panel=make('designed-panel');Object.assign(panel.style,{top:shape.panelTop+'px'});
                face.prepend(baffle,plate,panel);
            }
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
                const kind=dev.design?.screen.kind;
                if(kind!=='vu'&&kind!=='led')continue;
                const levels=dev.powered&&dev.meters?.visible!==false?dev.meters?.levels||[0,0]:[0,0];
                const fraction=index=>Math.max(0,Math.min(1,(audioDb(levels[index]||0)+48)/48));
                if(kind==='vu')dev.el.querySelectorAll('[data-designed-needle]').forEach(needle=>{
                    const angle=dampedNeedle(needle,-48+fraction(Number(needle.dataset.designedNeedle))*96,now,-48);
                    setAttributeIfChanged(needle,'transform',`rotate(${angle.toFixed(2)} 50 58)`);
                });
                else dev.el.querySelectorAll('[data-designed-led]').forEach(row=>{
                    const lit=String(Math.round(fraction(Number(row.dataset.designedLed))*12));
                    if(row.dataset.lit===lit)return;row.dataset.lit=lit;
                    [...row.querySelectorAll('i')].forEach((segment,index)=>segment.classList.toggle('is-lit',index<Number(lit)));
                });
            }
        }
