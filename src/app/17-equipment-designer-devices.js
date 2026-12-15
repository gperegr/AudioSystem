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
            Object.assign(el.dataset,{designButton:design.button,designPower:spec.kind==='rack'?design.power:'power',design:design.id||'draft',designBase:design.base,designMaterial:design.material,designTone:material.tone,designRows:String(shape.rows),screenColor:design.screen.color,designGrille:design.grille});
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
            // Controls: the real elements move, keeping their bindings; the design sets their models.
            const plan=EquipmentDesigner.arrangement(design),controls=make('designed-controls'),lowerControls=make('designed-controls designed-controls-lower');
            design.controls.forEach(key=>{
                const control=spec.controls[key],nodes=[...el.querySelectorAll(control.selector)].filter(node=>!face.contains(node));
                if(!nodes.length)return;
                const group=make('designed-control'),parts=make('designed-control-parts');group.dataset.control=key;
                nodes.forEach(node=>{
                    if(control.knob){node.dataset.interfaceKnob=design.knob;node.dataset.controlWidth=node.dataset.controlHeight=String(control.size);node.classList.toggle('designed-knob-large',control.size>=56);}
                    if(control.button&&!node.classList.contains('cd-tray'))node.dataset.buttonModel=design.button;
                    parts.appendChild(node);
                });
                group.append(parts,caption(control.short||control.label));(plan.bottom.includes(key)?lowerControls:controls).appendChild(group);
            });
            const power=el.querySelector('.power-control-panel');
            if(power){
                const button=power.querySelector('.power-btn'),size={power:[22,34],powerHorizontal:[34,22],chromeLever:[26,26]}[spec.kind==='rack'?design.power:'power'];
                if(button){button.dataset.controlWidth=String(size[0]);button.dataset.controlHeight=String(size[1]);}
                power.classList.add('designed-power');
            }
            let screen=null;
            if(design.screen.kind==='readout'&&spec.readout){screen=el.querySelector(spec.readout);screen?.classList.add('designed-screen','designed-readout');}
            else if(design.screen.kind==='vu'||design.screen.kind==='led'){screen=make(`designed-screen designed-${design.screen.kind}`);screen.innerHTML=designedScreenMarkup(design.screen.kind);screen.setAttribute('aria-hidden','true');}
            // Connections: the base's real sockets, grouped and labelled.
            const ports=make('designed-ports');
            design.ports.forEach(key=>{
                const group=spec.ports[key],sockets=group.nodes.map(node=>el.querySelector(`.port[data-node="${node}"]`)).filter(Boolean);
                if(!sockets.length)return;
                const box=make('designed-port-group'),row=make('designed-port-row');box.dataset.portGroup=key;
                sockets.forEach(socket=>{const cell=make('designed-port','span');cell.appendChild(socket);if(socket.dataset.channel){const mark=make('designed-port-channel','small');mark.textContent=socket.dataset.channel;cell.appendChild(mark);}row.appendChild(cell);});
                box.append(row,caption(group.short||group.label));box.title=group.label;ports.appendChild(box);
            });
            const plate=make('designed-nameplate');
            const brand=make('designed-brand','strong');brand.textContent=design.brand;const model=make('designed-model','span');model.textContent=design.name;
            plate.append(brand,model);
            if(spec.kind==='speaker'){
                const baffle=make('designed-baffle'),drivers=make('designed-drivers');
                const sizes=design.drivers===1?['full']:design.drivers===2?['tweeter','woofer']:['tweeter','mid','woofer'];
                sizes.forEach(size=>{const driver=make(`designed-driver designed-driver-${size}`,'span');driver.setAttribute('aria-hidden','true');drivers.appendChild(driver);});
                baffle.appendChild(drivers);
                if(design.grille!=='none'){const grille=make('designed-grille','span');grille.setAttribute('aria-hidden','true');baffle.appendChild(grille);}
                const panel=make('designed-panel');panel.append(controls,ports);if(power)panel.appendChild(power);
                face.append(baffle,plate,panel);
            }else{
                const main=make('designed-row designed-row-main');
                if(power)main.appendChild(power);
                main.appendChild(plate);if(screen)main.appendChild(screen);main.appendChild(controls);
                if(shape.rows===1)main.appendChild(ports);
                face.appendChild(main);
                if(shape.rows===2){const connections=make('designed-row designed-row-connections');if(lowerControls.children.length)connections.appendChild(lowerControls);connections.appendChild(ports);face.appendChild(connections);}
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
