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
                tray:{label:'Gaveta de disco',short:'Gaveta',selector:'.cd-tray',size:150}
            },
            ports:{out:{label:'Saída RCA L/R',short:'Saída',nodes:['outL','outR'],required:true}}},
        preamp:{type:'preDisplay',label:'Pré-amplificador',kind:'rack',defaultWidth:430,defaultHeight:100,readout:'.custom-pre-screen',defaultPorts:['line0','line1','phono','pre','phones'],
            controls:{
                volume:{label:'Volume',selector:'[data-integrated-knob="volume"]',size:72,required:true,knob:true},
                selector:{label:'Seletor de entradas',short:'Entrada',selector:'[data-pre-rotary]',size:72,knob:true},
                sources:{label:'Teclas de entrada',short:'Entradas',selector:'[data-integrated-source]',size:48,count:4,button:true},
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
                sources:{label:'Teclas de entrada',short:'Entradas',selector:'[data-integrated-source]',size:48,count:4,button:true},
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
        speakerPassive:{type:'spkPassiveWood',label:'Caixa passiva',kind:'speaker',defaultWidth:200,defaultHeight:320,
            controls:{},
            ports:{input:{label:'Borne para fio de caixa',short:'Bornes',nodes:['in'],required:true,wide:true}}}
    };
    // Measured from rendered fronts: an RCA socket takes 21 px, a speaker terminal 30 px, and
    // captions are 7.5 px capitals of about 5.4 px a character.
    const PORT_CELL=21,WIDE_CELL=30,GROUP_PAD=4,ROW_GAP=16,CONTROL_GAP=14,PORT_GAP=12,POWER_SIZE=30,PANEL_PAD=44,SIDE_PANELS=24,CAPTION_CHAR=5.4;
    const SCREEN_WIDTH={none:0,vu:144,led:122,readout:190};
    const captionWidth=text=>Math.round(String(text||'').length*CAPTION_CHAR);
    const controlWidth=control=>Math.max((control.size+6)*(control.count||1)-6,captionWidth(control.short||control.label));
    const portWidth=group=>Math.max(group.nodes.length*(group.wide?WIDE_CELL:PORT_CELL)+GROUP_PAD,captionWidth(group.short||group.label));
    const nameplateWidth=design=>Math.round(Math.min(150,Math.max(30,design.brand.length*10.5,design.name.length*5.6)));
    const rowWidth=(widths,gap=ROW_GAP)=>{const parts=widths.filter(width=>width>0);return parts.reduce((sum,width)=>sum+width,0)+Math.max(0,parts.length-1)*gap;};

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
        return design;
    }
    // Which row each part takes. Up to 70 mm everything shares one row; from 85 mm the nameplate,
    // screen and knobs sit on top and the buttons share the lower row with the connections.
    function arrangement(design){
        const spec=BASES[design.base],rows=spec.kind==='rack'&&design.height>=85?2:1;
        const knobs=design.controls.filter(key=>!spec.controls[key].button),buttons=design.controls.filter(key=>spec.controls[key].button);
        return rows===2?{rows,top:knobs,bottom:buttons}:{rows,top:[...knobs,...buttons],bottom:[]};
    }
    function layout(design){
        const spec=BASES[design.base];
        const widthPx=mm(design.width),heightPx=mm(design.height);
        const ports=rowWidth(design.ports.map(key=>portWidth(spec.ports[key])),PORT_GAP);
        const controls=keys=>rowWidth(keys.map(key=>controlWidth(spec.controls[key])),CONTROL_GAP);
        if(spec.kind==='speaker'){
            const panel=rowWidth([controls(design.controls),ports,spec.type==='spkActiveCompact'?POWER_SIZE:0],8)+24;
            return {widthPx,heightPx,rows:1,needWidth:panel,needHeight:mm(240),fits:panel<=widthPx};
        }
        const plan=arrangement(design),screen=SCREEN_WIDTH[design.screen.kind]||0;
        const top=[POWER_SIZE,nameplateWidth(design),screen,controls(plan.top)];
        const needWidth=PANEL_PAD+(design.material==='walnutSides'?SIDE_PANELS:0)+(plan.rows===2?Math.max(rowWidth(top),rowWidth([controls(plan.bottom),ports])):rowWidth([...top,ports]));
        return {widthPx,heightPx,rows:plan.rows,needWidth,needHeight:plan.rows===2?mm(85):mm(55),fits:needWidth<=widthPx};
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
        materialsFor,widthsFor,heightsFor,defaults,normalize,arrangement,layout,fittingWidths,validate,newId,readLibrary,writeLibrary};
    if(typeof module!=='undefined'&&module.exports)module.exports=api;else root.EquipmentDesigner=api;
})(globalThis);
