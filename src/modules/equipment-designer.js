/* Equipment designer: the bounded option space for user-built units, design validation and the
 * personal library. Each design starts from a base unit whose audio behaviour and signal rules it
 * keeps; the designer only chooses its size, finish, which controls, screens and connections are
 * fitted, and how they look. The app (src/app/17-equipment-designer-devices.js) builds the device. */
(function(root){
    'use strict';
    const STORAGE_KEY='audio-lab-equipment-designs-v1';
    const LIBRARY_LIMIT=60;
    // Physical scale shared with the catalogue: a 430 mm front is 760 px.
    const PX_PER_MM=760/430;
    const mm=value=>Math.round(value*PX_PER_MM);

    const RACK_WIDTHS=[215,330,430];
    const RACK_HEIGHTS=[55,70,85,100,135];
    const SPEAKER_WIDTHS=[150,200,260,320];
    const SPEAKER_HEIGHTS=[240,320,420,600,700];

    const RACK_MATERIALS={
        brushedSilver:{label:'Alumínio escovado prata',tone:'light'},
        brushedBlack:{label:'Alumínio escovado preto',tone:'dark'},
        champagne:{label:'Alumínio champanhe',tone:'light'},
        graphite:{label:'Grafite fosco',tone:'dark'},
        walnutSides:{label:'Prata com laterais de nogueira',tone:'light'},
        glassBlack:{label:'Vidro preto',tone:'dark'},
        creamEnamel:{label:'Esmalte creme',tone:'light'}
    };
    const SPEAKER_MATERIALS={
        walnut:{label:'Nogueira',tone:'dark'},
        oak:{label:'Carvalho claro',tone:'light'},
        blackLacquer:{label:'Laca preta',tone:'dark'},
        whiteLacquer:{label:'Laca branca',tone:'light'},
        graphite:{label:'Grafite fosco',tone:'dark'}
    };
    const KNOB_STYLES={machined:'Alumínio usinado',skirted:'Saia cromada',touchDisc:'Disco minimalista',faceted:'Hexagonal',silverFluted:'Alumínio canelado',blackAlloy:'Preto com aro prata',bakelite:'Baquelite',ivory:'Marfim',haloDisc:'Disco com halo',recessed:'Cilindro rebaixado'};
    const BUTTON_STYLES={modernGraphite:'Tecla grafite',vintageSteel:'Aço vintage',flushMetal:'Metal embutido',ivoryPiano:'Piano marfim',brassPill:'Pílula de latão',illuminatedBar:'Barra iluminada',key:'Tecla clássica'};
    const POWER_STYLES={power:'Basculante vertical',powerHorizontal:'Basculante horizontal',chromeLever:'Alavanca cromada'};
    const SCREEN_KINDS={none:'Sem tela',vu:'VU de ponteiro',led:'Barras de LED',readout:'Visor de informações'};
    const SCREEN_COLORS={amber:'Âmbar',blue:'Azul',green:'Verde',white:'Branco',red:'Vermelho'};
    const GRILLES={none:'Sem tela',fabricBlack:'Tecido preto',fabricGrey:'Tecido cinza',metalMesh:'Malha metálica'};

    // Controls: selector inside the base unit, footprint in px for layout and whether it is required.
    // Ports: groups of base port names; a required group is always fitted.
    const BASES={
        source:{type:'cdPlayer',label:'Fonte · CD Player',kind:'rack',defaultWidth:430,defaultHeight:70,readout:'.cd-lcd',
            controls:{
                play:{label:'Play/Pause',short:'Play',selector:'[data-source-play]',size:44,required:true,button:true},
                tray:{label:'Gaveta de disco',short:'Gaveta',selector:'.cd-tray',size:150,tray:true}
            },
            ports:{out:{label:'Saída RCA L/R',short:'Saída',nodes:['outL','outR'],required:true}}},
        preamp:{type:'preDisplay',label:'Pré-amplificador',kind:'rack',defaultWidth:430,defaultHeight:100,readout:'.custom-pre-screen',defaultControls:['volume','sources','bass','treble','balance','mute','direct'],defaultPorts:['line0','line1','phono','pre','phones'],
            controls:{
                volume:{label:'Volume',selector:'[data-integrated-knob="volume"]',size:72,required:true,knob:true,ring:.2},
                selector:{label:'Seletor de entradas',short:'Entrada',selector:'[data-pre-rotary]',size:72,knob:true},
                sources:{label:'Teclas de entrada',short:'Entradas',selector:'[data-integrated-source]',size:48,sourcePorts:['line0','line1','line2','phono'],button:true},
                bass:{label:'Graves',selector:'[data-integrated-knob="bass"]',size:44,knob:true},
                treble:{label:'Agudos',selector:'[data-integrated-knob="treble"]',size:44,knob:true},
                balance:{label:'Balanço',selector:'[data-integrated-knob="balance"]',size:44,knob:true},
                mute:{label:'Mudo',selector:'[data-pre-toggle="preMuted"]',size:44,button:true},
                direct:{label:'Direct',selector:'[data-integrated-direct]',size:60,button:true}
            },
            ports:{
                line0:{label:'Entrada de linha 1',short:'Linha 1',nodes:['line0L','line0R'],required:true},
                line1:{label:'Entrada de linha 2',short:'Linha 2',nodes:['line1L','line1R']},
                line2:{label:'Entrada de linha 3',short:'Linha 3',nodes:['line2L','line2R']},
                phono:{label:'Entrada phono',short:'Phono',nodes:['phonoL','phonoR']},
                pre:{label:'Saída de pré L/R',short:'Pré out',nodes:['preL','preR'],required:true},
                sub:{label:'Saída de subwoofer',short:'Sub',nodes:['subOut']},
                phones:{label:'Saída de fones',short:'Fones',nodes:['outPhone']}
            }},
        integrated:{type:'integratedBlue',label:'Amplificador integrado',kind:'rack',defaultWidth:430,defaultHeight:100,defaultPorts:['line0','line1','phono','speaker','phones'],
            controls:{
                volume:{label:'Volume',selector:'[data-integrated-knob="volume"]',size:72,required:true,knob:true},
                sources:{label:'Teclas de entrada',short:'Entradas',selector:'[data-integrated-source]',size:48,sourcePorts:['line0','line1','line2','phono'],button:true},
                bass:{label:'Graves',selector:'[data-integrated-knob="bass"]',size:44,knob:true},
                treble:{label:'Agudos',selector:'[data-integrated-knob="treble"]',size:44,knob:true},
                balance:{label:'Balanço',selector:'[data-integrated-knob="balance"]',size:44,knob:true},
                direct:{label:'Direct',selector:'[data-integrated-direct]',size:60,button:true}
            },
            ports:{
                line0:{label:'Entrada de linha 1',short:'Linha 1',nodes:['line0L','line0R'],required:true},
                line1:{label:'Entrada de linha 2',short:'Linha 2',nodes:['line1L','line1R']},
                line2:{label:'Entrada de linha 3',short:'Linha 3',nodes:['line2L','line2R']},
                phono:{label:'Entrada phono',short:'Phono',nodes:['phonoL','phonoR']},
                pre:{label:'Saída de pré L/R',short:'Pré out',nodes:['preL','preR']},
                speaker:{label:'Saída para caixas L/R',short:'Caixas',nodes:['speakerL','speakerR'],required:true,wide:true},
                phones:{label:'Saída de fones',short:'Fones',nodes:['outPhone']}
            }},
        power:{type:'powerStereo',label:'Amplificador de potência',kind:'rack',defaultWidth:430,defaultHeight:85,
            controls:{gain:{label:'Ganho L/R',short:'Ganho',selector:'[data-power-channel]',size:48,count:2,knob:true}},
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                inStereo:{label:'Entrada P10 estéreo',short:'P10',nodes:['inStereo']},
                speaker:{label:'Saída para caixas L/R',short:'Caixas',nodes:['outL','outR'],required:true,wide:true},
                link:{label:'Saída de linha (passagem)',short:'Linha out',nodes:['lineL','lineR']}
            }},
        headphone:{type:'headphoneAmp',label:'Amplificador de fones',kind:'rack',defaultWidth:330,defaultHeight:70,defaultScreen:'none',defaultPorts:['input','phones'],
            controls:{volume:{label:'Volume',selector:'.amp-volume-knob',size:56,required:true,knob:true}},
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                phones:{label:'Saída de fones P10',short:'Fones P10',nodes:['outPhone'],required:true},
                aux:{label:'Saída de fones P2',short:'Fones P2',nodes:['outAux']}
            }},
        speakerActive:{type:'spkActiveCompact',label:'Caixa ativa',kind:'speaker',defaultWidth:150,defaultHeight:240,
            controls:{volume:{label:'Volume',selector:'[data-sp="vol"]',size:40,knob:true}},
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                inStereo:{label:'Entrada P2 estéreo',short:'P2',nodes:['inStereo']}
            }},
        speakerPassive:{type:'spkPassiveWood',noPower:true,label:'Caixa passiva',kind:'speaker',defaultWidth:200,defaultHeight:320,
            controls:{},
            ports:{input:{label:'Borne para fio de caixa',short:'Bornes',nodes:['in'],required:true,wide:true}}}
    };
    // Every part of a front is a block with a known footprint. Sizes are measured from rendered
    // fronts and include the part's caption; blocks never overlap and keep MARGIN px between them.
    const GRID=8,MARGIN=6,GAP_X=16,GAP_Y=8,PAD_X=16,PAD_Y=8,SIDE_PANELS=18,CAPTION_H=14,CAPTION_CHAR=5.4;
    const SIZE_MIN=70,SIZE_MAX=150,SIZE_STEP=5,KNOB_RING=.12;
    const POWER_SWITCH={power:[22,34],powerHorizontal:[34,22],chromeLever:[26,26]};
    const SCREEN_BOX={vu:[144,52],led:[124,40],readout:[190,72]};
    const captionWidth=text=>Math.round(String(text||'').length*CAPTION_CHAR)+4;
    const nameplateWidth=design=>Math.round(Math.min(150,Math.max(30,design.brand.length*10.5,design.name.length*5.6)));
    const pick=(value,options,fallback)=>Object.hasOwn(options,value)?value:fallback;
    const pickNumber=(value,list,fallback)=>list.includes(Number(value))?Number(value):fallback;
    const cleanText=(value,max)=>String(value??'').replace(/[\u0000-\u001f<>]/g,'').replace(/\s+/g,' ').trim().slice(0,max);
    const materialsFor=base=>BASES[base]?.kind==='speaker'?SPEAKER_MATERIALS:RACK_MATERIALS;
    const widthsFor=base=>BASES[base]?.kind==='speaker'?SPEAKER_WIDTHS:RACK_WIDTHS;
    const heightsFor=base=>BASES[base]?.kind==='speaker'?SPEAKER_HEIGHTS:RACK_HEIGHTS;

    function defaults(base='integrated'){
        const spec=BASES[base]||BASES.integrated;base=BASES[base]?base:'integrated';
        return {version:1,id:'',base,name:spec.label,brand:'',width:spec.defaultWidth,height:spec.defaultHeight,
            material:spec.kind==='speaker'?'walnut':'brushedSilver',knob:'machined',button:'modernGraphite',power:'power',
            screen:{kind:spec.kind==='speaker'?'none':spec.defaultScreen||(spec.readout?'readout':'vu'),color:'amber'},
            controls:spec.defaultControls||Object.keys(spec.controls),ports:spec.defaultPorts||Object.keys(spec.ports),drivers:2,grille:'fabricBlack'};
    }
    // Every value is forced into its range, so a stored or imported design can never leave it.
    function normalize(input){
        const raw=input&&typeof input==='object'?input:{};
        const base=Object.hasOwn(BASES,raw.base)?raw.base:'integrated',spec=BASES[base],fallback=defaults(base);
        const controls=new Set(Array.isArray(raw.controls)?raw.controls.filter(key=>Object.hasOwn(spec.controls,key)):fallback.controls);
        const ports=new Set(Array.isArray(raw.ports)?raw.ports.filter(key=>Object.hasOwn(spec.ports,key)):fallback.ports);
        Object.entries(spec.controls).forEach(([key,control])=>{if(control.required)controls.add(key);});
        Object.entries(spec.ports).forEach(([key,port])=>{if(port.required)ports.add(key);});
        let screenKind=pick(raw.screen?.kind,SCREEN_KINDS,fallback.screen.kind);
        if(spec.kind==='speaker'||screenKind==='readout'&&!spec.readout)screenKind=spec.kind==='speaker'?'none':fallback.screen.kind==='readout'?'vu':fallback.screen.kind;
        const design={
            version:1,
            id:/^design_[a-z0-9]{6,24}$/.test(raw.id||'')?raw.id:'',
            base,
            name:cleanText(raw.name,32)||spec.label,
            brand:cleanText(raw.brand,16),
            width:pickNumber(raw.width,widthsFor(base),fallback.width),
            height:pickNumber(raw.height,heightsFor(base),fallback.height),
            material:pick(raw.material,materialsFor(base),fallback.material),
            knob:pick(raw.knob,KNOB_STYLES,fallback.knob),
            button:pick(raw.button,BUTTON_STYLES,fallback.button),
            power:pick(raw.power,POWER_STYLES,fallback.power),
            screen:{kind:screenKind,color:pick(raw.screen?.color,SCREEN_COLORS,fallback.screen.color)},
            controls:Object.keys(spec.controls).filter(key=>controls.has(key)),
            ports:Object.keys(spec.ports).filter(key=>ports.has(key)),
            drivers:Math.max(1,Math.min(3,Math.round(Number(raw.drivers))||fallback.drivers)),
            grille:pick(raw.grille,GRILLES,fallback.grille)
        };
        // Free sizes for knobs and keys, in 5 % steps; positions are grid cells inside the front.
        design.sizes={};
        for(const key of design.controls){
            const value=Number(raw.sizes?.[key]);
            if(!Number.isFinite(value))continue;
            const size=Math.max(SIZE_MIN,Math.min(SIZE_MAX,Math.round(value/SIZE_STEP)*SIZE_STEP));
            if(size!==100)design.sizes[key]=size;
        }
        design.layout={};
        const keys=new Set(blockList(design).map(block=>block.key));
        for(const [key,cell] of Object.entries(raw.layout&&typeof raw.layout==='object'?raw.layout:{})){
            const x=Number(cell?.x),y=Number(cell?.y);
            if(keys.has(key)&&Number.isInteger(x)&&Number.isInteger(y)&&x>=0&&y>=0&&x<200&&y<200)design.layout[key]={x,y};
        }
        return design;
    }
    const sizeOf=(design,key)=>(design.sizes?.[key]||100)/100;
    // One element of a control (a knob, a key, the tray) at the chosen size.
    function controlPart(control,scale){
        if(control.knob){const size=Math.round(control.size*scale);return {w:size,h:size,ring:Math.round(size*(control.ring||KNOB_RING))};}
        if(control.tray)return {w:Math.round(control.size*scale),h:Math.round(14*scale),ring:0};
        return {w:Math.round(control.size*scale),h:Math.round(22*scale),ring:0};
    }
    // Which of a control's elements are fitted: input keys follow the inputs the design has.
    function controlElements(design,control){
        const all=control.sourcePorts?control.sourcePorts.map((_,index)=>index):Array.from({length:control.count||1},(_,index)=>index);
        return control.sourcePorts?all.filter(index=>design.ports.includes(control.sourcePorts[index])):all;
    }
    // The blocks a design fits, in their natural reading order.
    function blockList(design){
        const spec=BASES[design.base],blocks=[],power=()=>{const [w,h]=POWER_SWITCH[spec.kind==='rack'?design.power:'power'];return {key:'power',kind:'power',label:'Energia',w:w+16,h:h+8,switch:{w,h}};};
        if(spec.kind==='rack'){
            blocks.push(power());
            blocks.push({key:'nameplate',kind:'nameplate',label:'Nome',w:nameplateWidth(design),h:30});
            if(design.screen.kind!=='none'){const [w,h]=SCREEN_BOX[design.screen.kind];blocks.push({key:'screen',kind:'screen',label:'Tela',w,h});}
        }
        const order=[...design.controls.filter(key=>!spec.controls[key].button),...design.controls.filter(key=>spec.controls[key].button)];
        for(const key of order){
            const control=spec.controls[key],part=controlPart(control,sizeOf(design,key)),elements=controlElements(design,control),count=elements.length;
            blocks.push({key:'c:'+key,kind:'control',control:key,label:control.label,part,elements,sizable:true,
                w:Math.max(count*part.w+(count-1)*6+2*part.ring,captionWidth(control.short||control.label)),h:part.h+2*part.ring+CAPTION_H});
        }
        for(const key of design.ports){
            const group=spec.ports[key],cell=group.wide?30:22,count=group.nodes.length;
            blocks.push({key:'p:'+key,kind:'port',port:key,label:group.label,w:Math.max(count*cell+(count-1)*4+8,captionWidth(group.short||group.label)),h:46});
        }
        if(spec.kind==='speaker'&&!spec.noPower)blocks.push(power());
        return blocks;
    }
    // Rows filled left to right, spread out a little and centred: the starting arrangement.
    function flow(blocks,area,breakBeforePorts){
        const rows=[];let row=null;
        for(const block of blocks){
            if(block.w>area.w)return null;
            const forced=breakBeforePorts&&block.kind==='port'&&row&&row.items[0].kind!=='port';
            if(!row||forced||row.w+GAP_X+block.w>area.w){row={items:[],w:0,h:0};rows.push(row);}
            row.w+=(row.items.length?GAP_X:0)+block.w;row.h=Math.max(row.h,block.h);row.items.push(block);
        }
        const total=rows.reduce((sum,item)=>sum+item.h,0)+Math.max(0,rows.length-1)*GAP_Y;
        if(total>area.h)return null;
        const positions=new Map();let y=area.y+Math.floor((area.h-total)/2);
        for(const item of rows){
            const spare=area.w-item.w,extra=item.items.length>1?Math.min(48,spare/(item.items.length-1)):0;
            let x=area.x+(spare-extra*(item.items.length-1))/2;
            for(const block of item.items){positions.set(block.key,{x:Math.round(x),y:Math.round(y+(item.h-block.h)/2)});x+=block.w+GAP_X+extra;}
            y+=item.h+GAP_Y;
        }
        return {positions,total};
    }
    const separated=(a,b)=>a.x>=b.x+b.w+MARGIN||b.x>=a.x+a.w+MARGIN||a.y>=b.y+b.h+MARGIN||b.y>=a.y+a.h+MARGIN;
    // Placement: positions the user chose come first while they stay inside and clear of each other;
    // every other block takes its place in the flow, or the nearest free spot. Nothing overlaps.
    function layout(design){
        const spec=BASES[design.base],widthPx=mm(design.width),heightPx=mm(design.height),blocks=blockList(design);
        let area,panelTop=null,fits=true;
        if(spec.kind==='speaker'){
            const probe=flow(blocks,{x:0,y:0,w:widthPx-24,h:10000},false),panel=(probe?probe.total:0)+12;
            if(!probe||panel>heightPx*.45)fits=false;
            panelTop=heightPx-12-Math.min(panel,Math.round(heightPx*.45));
            area={x:12,y:panelTop+6,w:widthPx-24,h:heightPx-12-panelTop-12};
        }else{
            const side=PAD_X+(design.material==='walnutSides'?SIDE_PANELS:0);
            area={x:side,y:PAD_Y,w:widthPx-2*side,h:heightPx-2*PAD_Y};
        }
        const inside=rect=>rect.x>=area.x&&rect.y>=area.y&&rect.x+rect.w<=area.x+area.w&&rect.y+rect.h<=area.y+area.h;
        const placed=[],clear=rect=>placed.every(other=>separated(rect,other));
        const pending=[];
        for(const block of blocks){
            const cell=design.layout?.[block.key];
            const rect=cell&&{...block,x:area.x+cell.x*GRID,y:area.y+cell.y*GRID,pinned:true};
            if(rect&&inside(rect)&&clear(rect))placed.push(rect);else pending.push(block);
        }
        const preferred=(flow(blocks,area,true)||flow(blocks,area,false))?.positions;
        const nearest=(block,want)=>{
            let best=null,distance=Infinity;
            for(let y=area.y;y+block.h<=area.y+area.h;y+=GRID/2)for(let x=area.x;x+block.w<=area.x+area.w;x+=GRID/2){
                const d=(x-want.x)**2+(y-want.y)**2;
                if(d<distance){const rect={...block,x,y};if(clear(rect)){best=rect;distance=d;}}
            }
            return best;
        };
        for(const block of pending){
            const want=preferred?.get(block.key)||{x:area.x,y:area.y},rect={...block,...want};
            const spot=inside(rect)&&clear(rect)?rect:nearest(block,want);
            if(spot)placed.push(spot);else fits=false;
        }
        const order=new Map(blocks.map((block,index)=>[block.key,index]));
        placed.sort((a,b)=>order.get(a.key)-order.get(b.key));
        return {widthPx,heightPx,area,panelTop,grid:GRID,margin:MARGIN,blocks:placed,fits};
    }
    // Where a block may go when moved to a grid cell: inside the front and clear of the others.
    function canPlace(design,key,cell){
        const shape=layout(design),block=shape.blocks.find(item=>item.key===key);if(!block)return false;
        const rect={...block,x:shape.area.x+cell.x*GRID,y:shape.area.y+cell.y*GRID};
        return rect.x>=shape.area.x&&rect.y>=shape.area.y&&rect.x+rect.w<=shape.area.x+shape.area.w&&rect.y+rect.h<=shape.area.y+shape.area.h
            &&shape.blocks.every(other=>other.key===key||separated(rect,other));
    }
    // The narrowest width that holds the chosen parts, for the editor to grey out the rest.
    function fittingWidths(design){
        return widthsFor(design.base).filter(width=>layout({...design,width}).fits);
    }
    function validate(design){
        const errors=[];const shape=layout(design);
        if(!shape.fits)errors.push('Os controles e conexões escolhidos não cabem nesta largura. Escolha uma frente mais larga, mais alta ou menos peças.');
        if(!design.name)errors.push('Dê um nome ao equipamento.');
        return errors;
    }
    function newId(){return 'design_'+Date.now().toString(36)+Math.random().toString(36).slice(2,8);}

    function readLibrary(storage){
        let raw=null;try{raw=JSON.parse(storage?.getItem(STORAGE_KEY)||'null');}catch{}
        const list=Array.isArray(raw?.designs)?raw.designs:[];
        const seen=new Set();
        return list.map(normalize).filter(design=>design.id&&!seen.has(design.id)&&seen.add(design.id)).slice(0,LIBRARY_LIMIT);
    }
    function writeLibrary(storage,designs){
        const list=designs.map(normalize).filter(design=>design.id).slice(0,LIBRARY_LIMIT);
        try{storage?.setItem(STORAGE_KEY,JSON.stringify({version:1,designs:list}));return true;}catch{return false;}
    }

    const api={STORAGE_KEY,LIBRARY_LIMIT,PX_PER_MM,mm,BASES,RACK_MATERIALS,SPEAKER_MATERIALS,KNOB_STYLES,BUTTON_STYLES,POWER_STYLES,SCREEN_KINDS,SCREEN_COLORS,GRILLES,
        GRID,SIZE_MIN,SIZE_MAX,SIZE_STEP,materialsFor,widthsFor,heightsFor,defaults,normalize,blockList,layout,canPlace,fittingWidths,validate,newId,readLibrary,writeLibrary};
    if(typeof module!=='undefined'&&module.exports)module.exports=api;else root.EquipmentDesigner=api;
})(globalThis);
