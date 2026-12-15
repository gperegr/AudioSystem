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
        walnutSides:{label:'Prata com laterais de nogueira',tone:'light',sides:'walnut'},
        oakSides:{label:'Prata com laterais de carvalho',tone:'light',sides:'oak'},
        cherrySides:{label:'Preto com laterais de cerejeira',tone:'dark',sides:'cherry'},
        rosewoodSides:{label:'Champanhe com laterais de jacarandá',tone:'light',sides:'rosewood'},
        glassBlack:{label:'Vidro preto',tone:'dark'},
        acrylicSmoke:{label:'Acrílico fumê',tone:'dark'},
        acrylicWhite:{label:'Acrílico branco',tone:'light'},
        anodizedBlue:{label:'Anodizado azul',tone:'dark'},
        anodizedRed:{label:'Anodizado vermelho',tone:'dark'},
        anodizedOlive:{label:'Anodizado verde-oliva',tone:'dark'},
        creamEnamel:{label:'Esmalte creme',tone:'light'}
    };
    const SPEAKER_MATERIALS={
        walnut:{label:'Nogueira',tone:'dark'},
        oak:{label:'Carvalho claro',tone:'light'},
        blackLacquer:{label:'Laca preta',tone:'dark'},
        whiteLacquer:{label:'Laca branca',tone:'light'},
        graphite:{label:'Grafite fosco',tone:'dark'},
        cherry:{label:'Cerejeira',tone:'dark'},
        rosewood:{label:'Jacarandá',tone:'dark'},
        ebony:{label:'Ébano',tone:'dark'}
    };
    // Free colours inside curated palettes: the paint over the chassis (keeping its texture), the
    // printing on the front and the ring of the knobs. Empty keeps what the finish brings.
    const PAINT_COLORS={
        black:{label:'Preto',hex:'#18191c',tone:'dark'},graphite:{label:'Grafite',hex:'#34373c',tone:'dark'},silver:{label:'Prata',hex:'#cdd1d5',tone:'light'},
        champagne:{label:'Champanhe',hex:'#dccaa2',tone:'light'},cream:{label:'Creme',hex:'#ece1c6',tone:'light'},white:{label:'Branco',hex:'#efefeb',tone:'light'},
        navy:{label:'Azul-marinho',hex:'#1f2d4d',tone:'dark'},oxblood:{label:'Vinho',hex:'#5c1f24',tone:'dark'},forest:{label:'Verde-floresta',hex:'#2b4032',tone:'dark'},
        orange:{label:'Laranja',hex:'#c4602b',tone:'dark'},sky:{label:'Azul-claro',hex:'#a9c6dc',tone:'light'}
    };
    const INK_COLORS={white:{label:'Branco',hex:'#f3f3ef'},black:{label:'Preto',hex:'#1c1d20'},gold:{label:'Dourado',hex:'#c9a54a'},
        red:{label:'Vermelho',hex:'#c8372d'},blue:{label:'Azul',hex:'#5aa9e6'},orange:{label:'Laranja',hex:'#f08a3a'},green:{label:'Verde',hex:'#5fbf7a'}};
    const RING_COLORS={silver:{label:'Prata',hex:'#cfd2d6'},black:{label:'Preto',hex:'#1b1b1d'},gold:{label:'Dourado',hex:'#caa64c'},
        copper:{label:'Cobre',hex:'#b26b3c'},red:{label:'Vermelho',hex:'#c0392b'},blue:{label:'Azul',hex:'#3d7fd1'}};
    // Small hardware: feet under the unit, rack handles at the sides of the front and visible screws.
    const FEET={round:'Borracha redonda',cone:'Cone metálico',tall:'Cilindro alto',flat:'Base plana'};
    const RACK_HANDLE_W=14,LED_RING_LIMIT=6;
    // Knob styles are models of the shared hardware library (Hardware knobs), so they turn and sound alike.
    const KNOB_STYLES={machined:'Alumínio usinado',skirted:'Saia cromada',touchDisc:'Disco minimalista',faceted:'Hexagonal',silverFluted:'Alumínio canelado',blackAlloy:'Preto com aro prata',bakelite:'Baquelite',ivory:'Marfim',haloDisc:'Disco com halo',recessed:'Cilindro rebaixado',
        rubber:'Borracha técnica',pointer:'Ponteiro de instrumento',flywheel:'Volante de sintonia',plainPlastic:'Plástico com ponteiro',monitorDial:'Alumínio de estúdio',inputDial:'Borracha canelada'};
    // Button styles: the look (styles/equipment/designed.css), the hardware model that gives the press its
    // travel and sound, and, for round or lever styles, their own proportions (width, height at 100 %).
    const BUTTON_STYLES={modernGraphite:'Tecla grafite',vintageSteel:'Aço vintage',flushMetal:'Metal embutido',ivoryPiano:'Piano marfim',brassPill:'Pílula de latão',illuminatedBar:'Barra iluminada',key:'Tecla clássica',
        roundCap:'Redondo preto',chromeDome:'Cúpula cromada',rubberPad:'Borracha macia',ledKey:'Tecla com LED',toggleLever:'Alavanca'};
    const BUTTON_HARDWARE={roundCap:'roundKey',chromeDome:'roundKey',rubberPad:'membrane',ledKey:'illuminatedBar',toggleLever:'toggle'};
    const BUTTON_SHAPES={roundCap:[26,26],chromeDome:[26,26],toggleLever:[18,28]};
    const POWER_STYLES={power:'Basculante vertical',powerHorizontal:'Basculante horizontal',chromeLever:'Alavanca cromada',batToggle:'Alavanca de metal',pushRing:'Botão com anel',pushSquare:'Tecla com LED',slideSwitch:'Chave deslizante'};
    const SCREEN_KINDS={none:'Sem tela',vu:'VU de ponteiro',vuSingle:'VU único',led:'Barras de LED',ledVertical:'Barras verticais',ledDots:'Pontos de LED',readout:'Visor de informações'};
    const SCREEN_COLORS={amber:'Âmbar',blue:'Azul',green:'Verde',white:'Branco',red:'Vermelho'};
    const GRILLES={none:'Sem tela',fabricBlack:'Tecido preto',fabricGrey:'Tecido cinza',metalMesh:'Malha metálica'};
    // Decoration printed or machined on the front, behind the parts: recessed panels, grooves, printed
    // lines and free text. Positions and sizes are pixels on the front; text sizes are fixed steps.
    const DECOR_KINDS={panel:'Painel embutido',groove:'Friso',line:'Linha serigrafada',text:'Texto livre'};
    const DECOR_LIMIT=12,DECOR_TEXT_MAX=24,CAPTION_MAX=12;
    const TEXT_SIZES={s:'Pequeno',m:'Médio',l:'Grande'},TEXT_PX={s:7,m:9,l:12};
    const DECOR_THICKNESS={groove:3,line:1};
    // The brand name: its typeface and how it is applied to the front.
    const LOGO_FONTS={sans:'Moderna',serif:'Serifada',script:'Cursiva',mono:'Técnica',wide:'Expandida'};
    const LOGO_STYLES={printed:'Serigrafado',engraved:'Gravado',embossed:'Em relevo',plate:'Placa metálica'};
    const LOGO_WIDTH={sans:1,serif:1.06,script:1.08,mono:1.22,wide:1.42};
    // Specifications a design may set, each from a fixed list or range. A base lists the ones it has, with
    // its own values as defaults; the simulation then uses the design's values (power, loads, voicing).
    const SPEC_FIELDS={
        watts:{label:'Potência por canal (8 Ω)',unit:'W',values:[10,20,30,40,50,60,80,100,120,150,200,250,300]},
        minOhms:{label:'Carga mínima',unit:'Ω',values:[2,4,8]},
        activeWatts:{label:'Amplificador interno',unit:'W',values:[10,20,36,50,80,120,150,200,300]},
        ohms:{label:'Impedância nominal',unit:'Ω',values:[4,6,8,16]},
        speakerWatts:{label:'Potência suportada',unit:'W',values:[20,30,40,60,80,100,150,200,300]},
        phonesVolts:{label:'Tensão máxima nos fones',unit:'V RMS',values:[1,1.5,2,2.5,3,4,6],phones:true},
        phonesOhms:{label:'Impedância de saída dos fones',unit:'Ω',values:[1,2,5,12,33,120],phones:true},
        bass:{label:'Graves',unit:'dB',min:-4,max:4,step:.5,tone:true},
        mid:{label:'Médios',unit:'dB',min:-4,max:4,step:.5,tone:true},
        treble:{label:'Agudos',unit:'dB',min:-4,max:4,step:.5,tone:true},
        cutoff:{label:'Extensão de graves',unit:'Hz',values:[0,40,55,70,90],tone:true},
        crossover:{label:'Corte do subwoofer',unit:'Hz',values:[80,100,120,150],tone:true},
        character:{label:'Caráter do amplificador',options:{valve:'Valvulado',transistor:'Transistor',classD:'Classe D'}}
    };
    // An amplifier's character changes its sound (saturation and even harmonics, from the same model the
    // catalogue's amplifiers use), whether its valves warm up, and the look the editor suggests for it.
    const CHARACTERS={
        valve:{label:'Valvulado',note:'Saturação suave e harmônicos pares marcados; as válvulas aquecem por alguns segundos ao ligar.',
            voicing:{bass:.6,treble:-1.1,drive:.95,asymmetry:.1,knee:-9,ratio:1.5},warmup:true,
            look:{material:'champagne',knob:'bakelite',button:'brassPill',power:'chromeLever',screen:{kind:'vu',color:'amber'},colors:{paint:'',ink:'',ring:'gold'},tubes:true}},
        transistor:{label:'Transistor',note:'Som firme e limpo, com um pouco de cor nos graves; liga na hora.',
            voicing:{bass:.15,treble:-.2,drive:.26,asymmetry:.012},
            look:{material:'brushedSilver',knob:'machined',button:'modernGraphite',power:'power',screen:{kind:'vu',color:'amber'},colors:{paint:'',ink:'',ring:''},tubes:false}},
        classD:{label:'Classe D',note:'Neutro e eficiente: quase nenhuma saturação, agudos abertos.',
            voicing:{bass:0,treble:.1,drive:.06,asymmetry:0},
            look:{material:'brushedBlack',knob:'touchDisc',button:'ledKey',power:'pushRing',screen:{kind:'ledDots',color:'white'},colors:{paint:'',ink:'',ring:''},tubes:false}}
    };
    const TUBE_BOX=[132,50];

    // Controls: selector inside the base unit, footprint in px for layout and whether it is required.
    // Ports: groups of base port names; a required group is always fitted.
    const BASES={
        source:{type:'cdPlayer',label:'Fonte · CD Player',kind:'rack',defaultWidth:430,defaultHeight:70,readout:'.cd-lcd',
            controls:{
                play:{label:'Play/Pause',short:'Play',selector:'[data-source-play]',size:44,required:true,button:true},
                tray:{label:'Gaveta de disco',short:'Gaveta',selector:'.cd-tray',size:150,tray:true}
            },
            ports:{out:{label:'Saída RCA L/R',short:'Saída',nodes:['outL','outR'],required:true}}},
        preamp:{type:'preDisplay',label:'Pré-amplificador',kind:'rack',defaultWidth:430,defaultHeight:100,readout:'.custom-pre-screen',defaultControls:['volume','sources','bass','treble','balance','mute','direct'],defaultPorts:['line0','line1','phono','pre','phones'],inputs:['line0','line1','line2','phono'],
            specs:{character:'transistor',phonesVolts:2.5,phonesOhms:2},
            controls:{
                volume:{label:'Volume',selector:'[data-integrated-knob="volume"]',size:72,required:true,knob:true,ring:.2},
                selector:{label:'Seletor de entradas',short:'Entrada',selector:'[data-pre-rotary]',size:72,knob:true},
                sources:{label:'Teclas de entrada',short:'Entradas',selector:'[data-integrated-source]',size:48,inputKeys:true,button:true},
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
        integrated:{type:'integratedBlue',label:'Amplificador integrado',kind:'rack',defaultWidth:430,defaultHeight:100,defaultPorts:['line0','line1','phono','speaker','phones'],inputs:['line0','line1','line2','phono'],
            specs:{character:'transistor',watts:100,minOhms:4,phonesVolts:2,phonesOhms:5},
            controls:{
                volume:{label:'Volume',selector:'[data-integrated-knob="volume"]',size:72,required:true,knob:true},
                sources:{label:'Teclas de entrada',short:'Entradas',selector:'[data-integrated-source]',size:48,inputKeys:true,button:true},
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
        power:{type:'powerStereo',label:'Amplificador de potência',kind:'rack',defaultWidth:430,defaultHeight:85,specs:{character:'transistor',watts:80,minOhms:8},
            controls:{gain:{label:'Ganho L/R',short:'Ganho',selector:'[data-power-channel]',size:48,count:2,knob:true,elementLabels:['Ganho L','Ganho R']}},
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                inStereo:{label:'Entrada P10 estéreo',short:'P10',nodes:['inStereo']},
                speaker:{label:'Saída para caixas L/R',short:'Caixas',nodes:['outL','outR'],required:true,wide:true},
                link:{label:'Saída de linha (passagem)',short:'Linha out',nodes:['lineL','lineR']}
            }},
        headphone:{type:'headphoneAmp',label:'Amplificador de fones',kind:'rack',defaultWidth:330,defaultHeight:70,defaultScreen:'none',defaultPorts:['input','phones'],specs:{character:'transistor',phonesVolts:3,phonesOhms:12},
            controls:{volume:{label:'Volume',selector:'.amp-volume-knob',size:56,required:true,knob:true}},
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                phones:{label:'Saída de fones P10',short:'Fones P10',nodes:['outPhone'],required:true},
                aux:{label:'Saída de fones P2',short:'Fones P2',nodes:['outAux']}
            }},
        speakerActive:{type:'spkActiveCompact',label:'Caixa ativa',kind:'speaker',defaultWidth:150,defaultHeight:240,specs:{activeWatts:36,bass:1.5,mid:.5,treble:.5,cutoff:70},
            controls:{volume:{label:'Volume',selector:'[data-sp="vol"]',size:40,knob:true}},
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                inStereo:{label:'Entrada P2 estéreo',short:'P2',nodes:['inStereo']}
            }},
        speakerPassive:{type:'spkPassiveWood',noPower:true,label:'Caixa passiva',kind:'speaker',defaultWidth:200,defaultHeight:320,specs:{ohms:8,speakerWatts:60,bass:1,mid:2.5,treble:-1.5,cutoff:0},
            controls:{},
            ports:{input:{label:'Borne para fio de caixa',short:'Bornes',nodes:['in'],required:true,wide:true}}},
        // A part with a fixed shape (box: natural width and height) moves whole and is scaled with its size.
        equalizer:{type:'eqStudio',label:'Equalizador gráfico',kind:'rack',defaultWidth:430,defaultHeight:135,defaultScreen:'none',
            controls:{
                bands:{label:'Faders de 7 bandas',short:'Equalizador',selector:'.graphic-eq-bank',box:[472,124],required:true},
                level:{label:'Nível de saída',short:'Nível',selector:'.graphic-eq-level',size:44,knob:true}
            },
            ports:{
                input:{label:'Entrada RCA L/R',short:'Entrada',nodes:['inL','inR'],required:true},
                inStereo:{label:'Entrada P10 estéreo',short:'P10 in',nodes:['inStereo']},
                output:{label:'Saída RCA L/R',short:'Saída',nodes:['outL','outR'],required:true},
                outStereo:{label:'Saída P10 estéreo',short:'P10 out',nodes:['outStereo']}
            }},
        // A deck is the unit's mechanism (reels, platter and arm): it keeps its place above the panel.
        tape:{type:'tapeDeck',label:'Tape deck de rolo',kind:'rack',widths:[330,430],heights:[250,270,300],defaultWidth:330,defaultHeight:270,readout:'.tape-readout',
            deck:{selector:'.tape-threading,.tape-reels',w:480,h:274,label:'Rolos e cabeçote'},
            controls:{
                back:{label:'Retroceder',short:'REW',selector:'[data-tape-back]',size:40,button:true},
                play:{label:'Play/Pause',short:'Play',selector:'[data-source-play]',size:40,required:true,button:true},
                stop:{label:'Parar',short:'Stop',selector:'[data-tape-stop]',size:40,button:true},
                forward:{label:'Avançar',short:'FF',selector:'[data-tape-forward]',size:40,button:true},
                level:{label:'Nível de saída',short:'Nível',selector:'[data-tape-level]',size:44,knob:true}
            },
            ports:{out:{label:'Saída RCA L/R',short:'Saída',nodes:['outL','outR'],required:true}}},
        turntable:{type:'turntable',label:'Toca-discos',kind:'rack',widths:[430],heights:[110,125,140],defaultWidth:430,defaultHeight:125,defaultScreen:'none',
            deck:{selector:'.at-deck',w:728,h:120,label:'Prato, braço e tampa'},
            controls:{
                startstop:{label:'Start/Stop',short:'Start/Stop',selector:'[data-tt="startstop"]',size:48,required:true,button:true},
                output:{label:'Saída LINE/PHONO',short:'Saída',selector:'[data-tt="output"]',box:[112,26]},
                pitch:{label:'Ajuste de pitch',short:'Pitch',selector:'[data-tt="pitch"]',box:[54,52]}
            },
            ports:{out:{label:'Saída RCA L/R',short:'Saída',nodes:['outL','outR'],required:true}}},
        subwoofer:{type:'subwoofer',label:'Subwoofer ativo',kind:'speaker',widths:[260,320,380],heights:[260,320,380],defaultWidth:320,defaultHeight:320,drivers:['woofer'],defaultGrille:'none',
            specs:{activeWatts:120,crossover:120},
            controls:{volume:{label:'Volume',selector:'[data-sp="vol"]',size:40,knob:true}},
            ports:{input:{label:'Entrada LFE (RCA)',short:'LFE',nodes:['in'],required:true}}}
    };
    // Every part of a front is a block with a known footprint. Sizes are measured from rendered
    // fronts and include the part's caption; blocks never overlap and keep MARGIN px between them.
    const GRID=8,FINE=8,MARGIN=6,GAP_DEFAULT=16,GAP_Y=8,PAD_X=16,PAD_Y=8,SIDE_PANELS=18,CAPTION_H=14,CAPTION_CHAR=5.4;
    const SIZE_MIN=70,SIZE_MAX=150,SIZE_STEP=5,KNOB_RING=.12;
    const POWER_SWITCH={power:[22,34],powerHorizontal:[34,22],chromeLever:[26,26],batToggle:[20,30],pushRing:[28,28],pushSquare:[30,24],slideSwitch:[40,18]};
    const SCREEN_BOX={vu:[144,52],vuSingle:[96,60],led:[124,40],ledVertical:[56,72],ledDots:[150,30],readout:[190,72]};
    const captionWidth=text=>Math.round(String(text||'').length*CAPTION_CHAR)+4;
    const nameplateWidth=design=>{
        const logo=design.logo||{font:'sans',style:'printed'},plate=logo.style==='plate'?14:0;
        return Math.round(Math.min(180,Math.max(30,design.brand.length*10.5*LOGO_WIDTH[logo.font],design.name.length*5.6)+plate));
    };
    const pick=(value,options,fallback)=>Object.hasOwn(options,value)?value:fallback;
    const pickNumber=(value,list,fallback)=>list.includes(Number(value))?Number(value):fallback;
    const cleanText=(value,max)=>String(value??'').replace(/[\u0000-\u001f<>]/g,'').replace(/\s+/g,' ').trim().slice(0,max).trim();
    const materialsFor=base=>BASES[base]?.kind==='speaker'?SPEAKER_MATERIALS:RACK_MATERIALS;
    const widthsFor=base=>BASES[base]?.widths||(BASES[base]?.kind==='speaker'?SPEAKER_WIDTHS:RACK_WIDTHS);
    const heightsFor=base=>BASES[base]?.heights||(BASES[base]?.kind==='speaker'?SPEAKER_HEIGHTS:RACK_HEIGHTS);
    // The drivers a speaker shows: a subwoofer always has its single woofer.
    const driverKinds=design=>BASES[design.base]?.drivers||(design.drivers===1?['full']:design.drivers===2?['tweeter','woofer']:['tweeter','mid','woofer']);

    function defaults(base='integrated'){
        const spec=BASES[base]||BASES.integrated;base=BASES[base]?base:'integrated';
        return {version:2,id:'',base,name:spec.label,brand:'',width:spec.defaultWidth,height:spec.defaultHeight,
            material:spec.kind==='speaker'?'walnut':'brushedSilver',knob:'machined',button:'modernGraphite',power:'power',
            screen:{kind:spec.kind==='speaker'?'none':spec.defaultScreen||(spec.readout?'readout':'vu'),color:'amber'},
            controls:spec.defaultControls||Object.keys(spec.controls),ports:spec.defaultPorts||Object.keys(spec.ports),drivers:2,grille:spec.defaultGrille||'fabricBlack',specs:{...spec.specs},
            logo:{font:'sans',style:'printed'},captions:{},decor:[],colors:{paint:'',ink:'',ring:''},
            lighting:{backlight:true,rings:[],leds:{}},hardware:{feet:'round',handles:false,screws:false}};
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
            version:2,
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
            drivers:spec.drivers?spec.drivers.length:Math.max(1,Math.min(3,Math.round(Number(raw.drivers))||fallback.drivers)),
            grille:pick(raw.grille,GRILLES,fallback.grille),
            logo:{font:pick(raw.logo?.font,LOGO_FONTS,'sans'),style:pick(raw.logo?.style,LOGO_STYLES,'printed')},
            colors:{paint:pick(raw.colors?.paint,PAINT_COLORS,''),ink:pick(raw.colors?.ink,INK_COLORS,''),ring:pick(raw.colors?.ring,RING_COLORS,'')},
            tubes:false,
            hardware:{feet:pick(raw.hardware?.feet,FEET,'round'),handles:spec.kind==='rack'&&raw.hardware?.handles===true,screws:raw.hardware?.screws===true},
            specs:{},sizes:{},styles:{},captions:{}
        };
        for(const [field,value] of Object.entries(spec.specs||{})){
            const rule=SPEC_FIELDS[field];
            if(rule.options){design.specs[field]=pick(raw.specs?.[field],rule.options,value);continue;}
            const input=Number(raw.specs?.[field]);
            design.specs[field]=!Number.isFinite(input)?value:rule.values?(rule.values.includes(input)?input:value):Math.max(rule.min,Math.min(rule.max,Math.round(input/rule.step)*rule.step));
        }
        // A window of glowing valves can be fitted to a valve amplifier.
        design.tubes=spec.kind==='rack'&&design.specs.character==='valve'&&raw.tubes===true;
        // Part captions the user renamed (input keys, knobs, sockets), short enough for a front.
        for(const block of blockList(design)){
            if(block.kind!=='control'&&block.kind!=='port')continue;
            const text=cleanText(raw.captions?.[block.key],CAPTION_MAX);
            if(text&&text!==block.caption)design.captions[block.key]=text;
        }
        // Each part has its own size (5 % steps) and knobs and buttons their own style; positions are grid
        // cells inside the front. Older designs sized a whole control group by its name.
        const blocks=blockList(design);
        for(const block of blocks){
            if(!block.sizable)continue;
            const value=Number(raw.sizes?.[block.key]??(block.control?raw.sizes?.[block.control]:undefined));
            if(!Number.isFinite(value))continue;
            const size=Math.max(SIZE_MIN,Math.min(SIZE_MAX,Math.round(value/SIZE_STEP)*SIZE_STEP));
            if(size!==100)design.sizes[block.key]=size;
        }
        for(const block of blocks){
            const style=raw.styles?.[block.key];if(!block.control||typeof style!=='string')continue;
            const options=spec.controls[block.control].knob?KNOB_STYLES:spec.controls[block.control].button?BUTTON_STYLES:null;
            if(options&&Object.hasOwn(options,style)&&style!==(options===KNOB_STYLES?design.knob:design.button))design.styles[block.key]=style;
        }
        design.layout={};
        const keys=new Set(blockList(design).map(block=>block.key));
        for(const [key,cell] of Object.entries(raw.layout&&typeof raw.layout==='object'?raw.layout:{})){
            const x=Number(cell?.x),y=Number(cell?.y);
            // Cells are grid units in 1/8 steps, so a part snapped to a guide keeps its exact pixel.
            if(keys.has(key)&&Number.isInteger(x*FINE)&&Number.isInteger(y*FINE)&&x>=0&&y>=0&&x<200&&y<200)design.layout[key]={x,y};
        }
        design.decor=normalizeDecor(raw.decor,design);
        // Lighting: needle meters lit from behind (or not), LED rings around chosen knobs and an LED colour per part.
        const blocks2=blockList(design),knobs=new Set(blocks2.filter(block=>block.kind==='control'&&spec.controls[block.control].knob).map(block=>block.key));
        const lit=new Set(blocks2.filter(block=>block.kind==='screen'||block.kind==='power'||knobs.has(block.key)||(block.kind==='control'&&spec.controls[block.control].button)).map(block=>block.key));
        const leds={};for(const [key,color] of Object.entries(raw.lighting?.leds&&typeof raw.lighting.leds==='object'?raw.lighting.leds:{}))if(lit.has(key)&&Object.hasOwn(SCREEN_COLORS,color)&&color!==design.screen.color)leds[key]=color;
        design.lighting={backlight:raw.lighting?.backlight!==false,rings:[...new Set(Array.isArray(raw.lighting?.rings)?raw.lighting.rings:[])].filter(key=>knobs.has(key)).slice(0,LED_RING_LIMIT),leds};
        return design;
    }
    // Decoration items stay on the front: a stored item off the edge is moved back inside.
    function decorBox(item,widthPx,heightPx){
        let w=Math.round(Number(item.w)),h=Math.round(Number(item.h));
        if(item.kind==='text'){const px=TEXT_PX[item.size];h=Math.round(px*1.5);w=Math.round(Math.max(1,item.text.length)*px*.78)+6;}
        else if(item.kind==='panel'){w=Number.isFinite(w)?w:160;h=Number.isFinite(h)?h:48;w=Math.max(24,Math.min(widthPx,w));h=Math.max(12,Math.min(heightPx,h));}
        else{
            const vertical=!!item.vertical,thick=DECOR_THICKNESS[item.kind],length=vertical?h:w;
            const size=Math.max(16,Math.min(vertical?heightPx:widthPx,Number.isFinite(length)?length:120));
            w=vertical?thick:size;h=vertical?size:thick;
        }
        w=Math.min(w,widthPx);h=Math.min(h,heightPx);
        const x=Math.max(0,Math.min(widthPx-w,Math.round(Number(item.x)||0))),y=Math.max(0,Math.min(heightPx-h,Math.round(Number(item.y)||0)));
        return {x,y,w,h};
    }
    function normalizeDecor(list,design){
        const widthPx=mm(design.width),heightPx=mm(design.height),seen=new Set(),items=[];
        for(const raw of Array.isArray(list)?list:[]){
            if(items.length>=DECOR_LIMIT||!raw||!Object.hasOwn(DECOR_KINDS,raw.kind))continue;
            let id=/^[a-z0-9]{1,10}$/.test(raw.id||'')?raw.id:'';
            if(!id||seen.has(id)){let n=items.length+1;while(seen.has('d'+n))n++;id='d'+n;}
            seen.add(id);
            const item={id,kind:raw.kind};
            if(raw.kind==='text'){item.text=cleanText(raw.text,DECOR_TEXT_MAX)||'TEXTO';item.size=pick(raw.size,TEXT_SIZES,'m');}
            if(raw.kind==='groove'||raw.kind==='line')item.vertical=!!raw.vertical;
            Object.assign(item,decorBox({...raw,...item},widthPx,heightPx));
            items.push(item);
        }
        return items;
    }
    // Adds, moves, resizes or edits one decoration item; the result is normalized, so it stays on the front.
    function addDecor(design,kind,at){
        if(!Object.hasOwn(DECOR_KINDS,kind)||design.decor.length>=DECOR_LIMIT)return null;
        const widthPx=mm(design.width),heightPx=mm(design.height);let n=1;while(design.decor.some(item=>item.id==='d'+n))n++;
        const base={id:'d'+n,kind,text:'INPUT',size:'m',w:kind==='panel'?Math.round(widthPx*.3):Math.round(widthPx*.25),h:kind==='panel'?Math.round(heightPx*.45):3};
        const box=decorBox({...base,x:0,y:0},widthPx,heightPx);
        // New items start at the centre, each a little further down and right so they do not stack.
        const step=(design.decor.length%6)*10;
        base.x=at?.x??Math.round((widthPx-box.w)/2)+step;base.y=at?.y??Math.round((heightPx-box.h)/2)+step;
        return {design:normalize({...design,decor:[...design.decor,base]}),id:base.id};
    }
    const updateDecor=(design,id,patch)=>normalize({...design,decor:design.decor.map(item=>item.id===id?{...item,...patch}:item)});
    const removeDecor=(design,id)=>normalize({...design,decor:design.decor.filter(item=>item.id!==id)});
    const sizeOf=(design,key)=>(design.sizes?.[key]||100)/100;
    // The style a knob or button part shows: its own, or the design's general one.
    function styleOf(design,key){
        const spec=BASES[design.base],control=key.startsWith('c:')?spec?.controls[key.slice(2).split('.')[0]]:null;
        if(!control||!(control.knob||control.button))return null;
        return design.styles?.[key]||(control.knob?design.knob:design.button);
    }
    // One element of a control (a knob, a key, the tray) at the chosen size and style.
    function controlPart(control,scale,style){
        if(control.knob){const size=Math.round(control.size*scale);return {w:size,h:size,ring:Math.round(size*(control.ring||KNOB_RING))};}
        if(control.tray)return {w:Math.round(control.size*scale),h:Math.round(14*scale),ring:0};
        if(control.box)return {w:Math.round(control.box[0]*scale),h:Math.round(control.box[1]*scale),ring:0,box:{w:control.box[0],h:control.box[1],scale}};
        const shape=BUTTON_SHAPES[style];
        if(shape)return {w:Math.round(shape[0]*scale),h:Math.round(shape[1]*scale),ring:0};
        return {w:Math.round(control.size*scale),h:Math.round(22*scale),ring:0};
    }
    // Which of a control's elements are fitted: input keys follow the inputs the design has.
    function controlElements(design,control){
        return control.inputKeys?fittedInputs(design):Array.from({length:control.count||1},(_,index)=>index);
    }
    // A control with several elements (input keys, L/R gain) is one part per element, each placed,
    // sized and styled on its own; its key is "c:<control>.<element>".
    const multiple=control=>!!(control.inputKeys||control.count>1);
    function elementLabel(spec,control,index){
        if(control.inputKeys){const port=spec.ports[spec.inputs[index]];return port?.short||port?.label||String(index+1);}
        return control.elementLabels?.[index]||`${control.short||control.label} ${index+1}`;
    }
    const controlOfKey=key=>typeof key==='string'&&key.startsWith('c:')?key.slice(2).split('.')[0]:null;
    // The blocks a design fits, in their natural reading order.
    function blockList(design){
        const spec=BASES[design.base],blocks=[];
        const power=()=>{const style=spec.kind==='rack'?design.power:'power',scale=sizeOf(design,'power'),[bw,bh]=POWER_SWITCH[style]||POWER_SWITCH.power,w=Math.round(bw*scale),h=Math.round(bh*scale);return {key:'power',kind:'power',label:'Chave de energia',w:w+16,h:h+8,switch:{w,h},sizable:true};};
        if(spec.kind==='rack'){
            blocks.push(power());
            blocks.push({key:'nameplate',kind:'nameplate',label:'Placa com o nome',w:nameplateWidth(design),h:30});
            if(design.tubes){
                const scale=sizeOf(design,'tubes');
                blocks.push({key:'tubes',kind:'tubes',label:'Janela de válvulas',w:Math.round(TUBE_BOX[0]*scale),h:Math.round(TUBE_BOX[1]*scale),screen:{w:TUBE_BOX[0],h:TUBE_BOX[1],scale},sizable:true});
            }
            if(design.screen.kind!=='none'){
                const scale=sizeOf(design,'screen'),[bw,bh]=SCREEN_BOX[design.screen.kind];
                blocks.push({key:'screen',kind:'screen',label:SCREEN_KINDS[design.screen.kind],w:Math.round(bw*scale),h:Math.round(bh*scale),screen:{w:bw,h:bh,scale},sizable:true});
            }
        }
        const order=[...design.controls.filter(key=>!spec.controls[key].button),...design.controls.filter(key=>spec.controls[key].button)];
        for(const key of order){
            const control=spec.controls[key],many=multiple(control);
            for(const index of many?controlElements(design,control):[0]){
                const blockKey=many?`c:${key}.${index}`:'c:'+key,style=styleOf(design,blockKey),part=controlPart(control,sizeOf(design,blockKey),style);
                const natural=many?elementLabel(spec,control,index):control.short||control.label,caption=design.captions?.[blockKey]||natural;
                blocks.push({key:blockKey,kind:'control',control:key,element:index,label:many?`${control.label} · ${natural}`:control.label,caption,natural,style,part,elements:[index],sizable:true,
                    w:Math.max(part.w+2*part.ring,captionWidth(caption)),h:part.h+2*part.ring+CAPTION_H});
            }
        }
        for(const key of design.ports){
            const group=spec.ports[key],cell=group.wide?30:22,count=group.nodes.length,natural=group.short||group.label,caption=design.captions?.['p:'+key]||natural;
            blocks.push({key:'p:'+key,kind:'port',port:key,label:group.label,caption,natural,w:Math.max(count*cell+(count-1)*4+8,captionWidth(caption)),h:46});
        }
        if(spec.kind==='speaker'&&!spec.noPower)blocks.push(power());
        return blocks;
    }
    // Rows filled left to right in reading order, each row a compact group centred on the front and
    // the rows spread evenly in height: tidy, and it leaves free room to move parts into.
    function flow(blocks,area,breakBeforePorts,GAP_X=GAP_DEFAULT){
        const rows=[];let row=null;
        for(const block of blocks){
            if(block.w>area.w)return null;
            const forced=breakBeforePorts&&block.kind==='port'&&row&&row.items[0].kind!=='port';
            if(!row||forced||row.w+GAP_X+block.w>area.w){row={items:[],w:0,h:0};rows.push(row);}
            row.w+=(row.items.length?GAP_X:0)+block.w;row.h=Math.max(row.h,block.h);row.items.push(block);
        }
        const total=rows.reduce((sum,item)=>sum+item.h,0)+Math.max(0,rows.length-1)*GAP_Y;
        if(total>area.h)return null;
        const positions=new Map(),gap=(area.h-total)/(rows.length+1);
        const snap=(value,origin,limit)=>Math.min(origin+Math.floor((limit-origin)/GRID)*GRID,origin+Math.round((value-origin)/GRID)*GRID);
        let y=area.y+gap;
        for(const item of rows){
            let x=area.x+(area.w-item.w)/2;
            for(const block of item.items){
                positions.set(block.key,{x:snap(x,area.x,area.x+area.w-block.w),y:snap(y+(item.h-block.h)/2,area.y,area.y+area.h-block.h)});
                x+=block.w+GAP_X;
            }
            y+=item.h+GAP_Y+gap;
        }
        return {positions,total};
    }
    const separated=(a,b)=>a.x>=b.x+b.w+MARGIN||b.x>=a.x+a.w+MARGIN||a.y>=b.y+b.h+MARGIN||b.y>=a.y+a.h+MARGIN;
    // Placement: positions the user chose come first while they stay inside and clear of each other;
    // every other block takes its place in the flow, or the nearest free spot. Nothing overlaps.
    function layout(design,options={}){
        const spec=BASES[design.base],widthPx=mm(design.width),heightPx=mm(design.height),blocks=blockList(design);
        let area,panelTop=null,deck=null,fits=true;
        if(spec.kind==='speaker'){
            const probe=flow(blocks,{x:0,y:0,w:widthPx-24,h:10000},false),panel=(probe?probe.total:0)+12;
            if(!probe||panel>heightPx*.45)fits=false;
            panelTop=heightPx-12-Math.min(panel,Math.round(heightPx*.45));
            area={x:12,y:panelTop+6,w:widthPx-24,h:heightPx-12-panelTop-12};
        }else{
            const side=PAD_X+(RACK_MATERIALS[design.material]?.sides?SIDE_PANELS:0)+(design.hardware?.handles?RACK_HANDLE_W:0);
            // The deck (reels, platter) sits centred at the top; the parts use the panel under it.
            if(spec.deck){
                const scale=Math.min(1,(widthPx-2*(side-PAD_X+8))/spec.deck.w),w=Math.round(spec.deck.w*scale),h=Math.round(spec.deck.h*scale);
                deck={x:Math.round((widthPx-w)/2),y:PAD_Y,w,h,scale};
            }
            const top=deck?deck.y+deck.h+4:PAD_Y;
            area={x:side,y:top,w:widthPx-2*side,h:heightPx-top-PAD_Y};
        }
        const inside=rect=>rect.x>=area.x&&rect.y>=area.y&&rect.x+rect.w<=area.x+area.w&&rect.y+rect.h<=area.y+area.h;
        const placed=[],clear=rect=>placed.every(other=>separated(rect,other));
        const pending=[],ordered=options.first?[...blocks.filter(block=>block.key===options.first),...blocks.filter(block=>block.key!==options.first)]:blocks;
        for(const block of ordered){
            const cell=design.layout?.[block.key];
            const rect=cell&&{...block,x:area.x+cell.x*GRID,y:area.y+cell.y*GRID,pinned:true};
            if(rect&&inside(rect)&&clear(rect))placed.push(rect);else pending.push(rect?{...block,want:{x:rect.x,y:rect.y}}:block);
        }
        // A crowded front tightens the gaps between parts before giving up the tidy rows.
        let preferred=null;
        for(const gap of [16,12,8]){preferred=(flow(blocks,area,true,gap)||flow(blocks,area,false,gap))?.positions;if(preferred)break;}
        const nearest=(block,want)=>{
            let best=null,distance=Infinity;
            for(let y=area.y;y+block.h<=area.y+area.h;y+=GRID)for(let x=area.x;x+block.w<=area.x+area.w;x+=GRID){
                const d=(x-want.x)**2+(y-want.y)**2;
                if(d<distance){const rect={...block,x,y};if(clear(rect)){best=rect;distance=d;}}
            }
            return best;
        };
        // A part whose chosen spot is taken moves to the nearest free cell; a new part starts from its
        // place in the automatic arrangement.
        for(const {want:own,...block} of pending){
            const want=own||preferred?.get(block.key)||{x:area.x,y:area.y},rect={...block,...want};
            const spot=!own&&inside(rect)&&clear(rect)?rect:nearest(block,want);
            if(spot)placed.push(spot);else fits=false;
        }
        const order=new Map(blocks.map((block,index)=>[block.key,index]));
        placed.sort((a,b)=>order.get(a.key)-order.get(b.key));
        // Tidy: every part sits in the automatic rows (no part had to search for a free spot).
        return {widthPx,heightPx,area,panelTop,deck,grid:GRID,margin:MARGIN,blocks:placed,fits,tidy:!!preferred};
    }
    const fine=value=>Math.round(value*FINE)/FINE,fineFloor=value=>Math.floor(value*FINE+1e-9)/FINE;
    const cellOf=(shape,block)=>({x:fine((block.x-shape.area.x)/GRID),y:fine((block.y-shape.area.y)/GRID)});
    // The cells a part may use: its whole footprint stays inside the usable area of the front.
    const limitsFor=(area,block)=>({maxX:fineFloor((area.w-block.w)/GRID),maxY:fineFloor((area.h-block.h)/GRID)});
    function cellLimits(shape,key){
        const block=shape.blocks.find(item=>item.key===key);if(!block)return null;
        const limits=limitsFor(shape.area,block);return {maxX:Math.max(0,limits.maxX),maxY:Math.max(0,limits.maxY)};
    }
    const clampCell=(limits,cell)=>({x:Math.max(0,Math.min(limits.maxX,fine(cell.x))),y:Math.max(0,Math.min(limits.maxY,fine(cell.y)))});
    // Smart guides: while a part is dragged its edges and centre snap to the usable area's edges and
    // centre and to the other parts' edges and centres, within a few pixels; elsewhere it follows the grid.
    function snapGuides(shape,key,rect,threshold=5,extra=[]){
        const area=shape.area,others=shape.blocks.filter(item=>item.key!==key);
        const targets=[{x:area.x,y:area.y,w:area.w,h:area.h,area:true},...others,...extra];
        const solve=(pos,size,axis)=>{
            const start=axis==='x'?'x':'y',length=axis==='x'?'w':'h';
            let best=null;
            for(const target of targets){
                const lines=[target[start],target[start]+target[length]/2,target[start]+target[length]];
                for(const line of lines)for(const [offset,edge] of [[0,'start'],[size/2,'centre'],[size,'end']]){
                    const delta=line-(pos+offset);
                    if(Math.abs(delta)<=threshold&&(!best||Math.abs(delta)<Math.abs(best.delta)))best={delta,line,target,edge};
                }
            }
            return best;
        };
        const bx=solve(rect.x,rect.w,'x'),by=solve(rect.y,rect.h,'y');
        const grid=(value,origin)=>origin+Math.round((value-origin)/GRID)*GRID;
        // Decoration moves by the pixel; parts follow the grid between guides.
        const free=key.startsWith('d:');
        const x=bx?rect.x+bx.delta:free?Math.round(rect.x):grid(rect.x,area.x),y=by?rect.y+by.delta:free?Math.round(rect.y):grid(rect.y,area.y);
        const guides=[];
        // Each guide spans the dragged part and everything that lines up on it.
        const span=(axis,line)=>{
            const along=axis==='x'?'y':'x',size=axis==='x'?'h':'w',edge=axis==='x'?'x':'y',length=axis==='x'?'w':'h',me={x,y,w:rect.w,h:rect.h};
            const hits=[me,...targets.filter(target=>[target[edge],target[edge]+target[length]/2,target[edge]+target[length]].some(value=>Math.abs(value-line)<.5))];
            const from=Math.min(...hits.map(item=>item[along])),to=Math.max(...hits.map(item=>item[along]+item[size]));
            guides.push({axis,at:line,from,to,area:hits.some(item=>item.area)});
        };
        if(bx)span('x',bx.line);
        if(by)span('y',by.line);
        return {x,y,cell:{x:fine((x-area.x)/GRID),y:fine((y-area.y)/GRID)},guides};
    }
    // Every part's current cell. Once the user moves anything the whole front is fixed this way, so
    // nothing else jumps around; parts added later take the nearest free cell.
    function freeze(design,shape=layout(design)){
        return Object.fromEntries(shape.blocks.map(block=>[block.key,cellOf(shape,block)]));
    }
    // Moves (or, with new sizes in the design, resizes) one part and pushes the parts it lands on to
    // the nearest free cells. The result is a valid front or an error; the part never leaves the
    // usable area: a cell past the edge is clamped to the last one inside.
    function settle(design,key,cell){
        const current=Object.keys(design.layout||{}).length?design.layout:freeze(design);
        const probe=layout({...design,layout:{}}),block=blockList(design).find(item=>item.key===key);
        if(!block)return {error:'missing'};
        const limits=limitsFor(probe.area,block);
        if(limits.maxX<0||limits.maxY<0)return {error:'tooLarge'};
        const target=clampCell(limits,cell??current[key]??{x:0,y:0});
        const next={...design,layout:{...current,[key]:target}};
        const shape=layout(next,{first:key}),moved=shape.blocks.find(item=>item.key===key);
        if(!shape.fits||!moved||cellOf(shape,moved).x!==target.x||cellOf(shape,moved).y!==target.y)return {error:'blocked',cell:target};
        const cells=freeze(next,shape);
        const displaced=Object.keys(cells).filter(other=>other!==key&&current[other]&&(current[other].x!==cells[other].x||current[other].y!==cells[other].y));
        return {design:{...next,layout:cells},shape,cell:target,displaced};
    }
    const moveBlock=(design,key,cell)=>settle(design,key,cell);
    function resizeBlock(design,key,size){
        const value=Math.max(SIZE_MIN,Math.min(SIZE_MAX,Math.round(size/SIZE_STEP)*SIZE_STEP));
        const sizes={...design.sizes};if(value===100)delete sizes[key];else sizes[key]=value;
        const cells=Object.keys(design.layout||{}).length?design.layout:freeze(design);
        // The part grows around its centre (shifting back inside at an edge) and pushes what it now covers.
        const grown={...design,sizes,layout:cells},before=blockList(design).find(item=>item.key===key),after=blockList(grown).find(item=>item.key===key);
        if(!before||!after||!cells[key])return settle(grown,key,cells[key]);
        return settle(grown,key,{x:fine(cells[key].x-(after.w-before.w)/2/GRID),y:fine(cells[key].y-(after.h-before.h)/2/GRID)});
    }
    // Cells where a part fits without pushing anything: the free room the editor shows while dragging.
    function freeCells(design,key,shape=layout(design)){
        const block=shape.blocks.find(item=>item.key===key),fit=cellLimits(shape,key);if(!block)return null;
        const limits={maxX:Math.floor(fit.maxX),maxY:Math.floor(fit.maxY)};
        const others=shape.blocks.filter(item=>item.key!==key),mask=new Uint8Array((limits.maxX+1)*(limits.maxY+1));
        for(let y=0;y<=limits.maxY;y++)for(let x=0;x<=limits.maxX;x++){
            const rect={x:shape.area.x+x*GRID,y:shape.area.y+y*GRID,w:block.w,h:block.h};
            mask[y*(limits.maxX+1)+x]=others.every(other=>separated(rect,other))?1:0;
        }
        return {columns:limits.maxX+1,rows:limits.maxY+1,mask};
    }
    // The inputs a design fits, as indices of the base's input selector (keys and rotary alike).
    function fittedInputs(design){
        const inputs=BASES[design.base]?.inputs;
        return inputs?inputs.map((port,index)=>design.ports.includes(port)?index:-1).filter(index=>index>=0):[];
    }
    // A change that can change a part's footprint (a style, a longer caption) settles around its centre like a resize.
    function reshape(design,key,patch){
        const cells=Object.keys(design.layout||{}).length?design.layout:freeze(design);
        const next={...design,...patch,layout:cells},before=blockList(design).find(item=>item.key===key),after=blockList(next).find(item=>item.key===key);
        if(!before||!after||!cells[key])return settle(next,key,cells[key]);
        return settle(next,key,{x:fine(cells[key].x-(after.w-before.w)/2/GRID),y:fine(cells[key].y-(after.h-before.h)/2/GRID)});
    }
    function restyleBlock(design,key,style){
        const styles={...design.styles};if(style)styles[key]=style;else delete styles[key];
        return reshape(design,key,{styles});
    }
    function relabelBlock(design,key,text){
        const captions={...design.captions},value=cleanText(text,CAPTION_MAX),block=blockList(design).find(item=>item.key===key);
        if(!block||(block.kind!=='control'&&block.kind!=='port'))return {error:'missing'};
        if(value&&value!==block.natural)captions[key]=value;else delete captions[key];
        return reshape(design,key,{captions});
    }
    // What the simulation uses from a design's specifications; null keeps the base unit's own values.
    function ampSpec(design){
        const specs=design?.specs;if(!Number.isFinite(specs?.watts))return null;
        const powerByOhms={8:specs.watts};
        if(specs.minOhms<=4)powerByOhms[4]=Math.round(specs.watts*1.6);
        if(specs.minOhms<=2)powerByOhms[2]=Math.round(specs.watts*2.4);
        return {watts:specs.watts,minOhms:specs.minOhms,powerByOhms};
    }
    function phonesSpec(design){
        const specs=design?.specs;if(!Number.isFinite(specs?.phonesVolts)||!design.ports.some(port=>port==='phones'||port==='aux'))return null;
        return {voltsRms:specs.phonesVolts,currentRms:Math.round(Math.max(.04,Math.min(.25,specs.phonesVolts*.03))*1000)/1000,outputOhms:specs.phonesOhms};
    }
    function passiveSpec(design){const specs=design?.specs;return Number.isFinite(specs?.ohms)?{ohms:specs.ohms,watts:specs.speakerWatts}:null;}
    function activeSpec(design){const specs=design?.specs;return Number.isFinite(specs?.activeWatts)?{watts:specs.activeWatts,inputOhms:10000}:null;}
    function character(design){
        const entry=CHARACTERS[design?.specs?.character];
        return entry?{key:design.specs.character,label:entry.label,voicing:{...entry.voicing},warmup:!!entry.warmup}:null;
    }
    // The look that suits a character: finish, knobs, keys, switch, meter and, for valves, the valve window.
    function suggestedLook(design){
        const entry=CHARACTERS[design?.specs?.character];if(!entry)return null;
        const look=entry.look,patch={material:look.material,knob:look.knob,button:look.button,colors:{...design.colors,...look.colors},tubes:look.tubes};
        if(BASES[design.base].kind==='rack')Object.assign(patch,{power:look.power,screen:{...look.screen}});
        // On a front that is still arranged automatically, take the lowest height that keeps the rows tidy.
        if(!Object.keys(design.layout||{}).length){
            const next=normalize({...design,...patch,layout:{}});
            if(!layout(next).tidy){const height=heightsFor(design.base).find(value=>value>=design.height&&layout({...next,height:value}).tidy);if(height)patch.height=height;}
        }
        return patch;
    }
    // A speaker's voicing: three tone bands and an optional bass roll-off, as the catalogue's simpler profiles.
    function voicing(design){
        const specs=design?.specs;
        if(Number.isFinite(specs?.crossover))return {label:`Subwoofer · corte em ${specs.crossover} Hz`,curveMinDb:-36,filterSpecs:[{type:'lowpass',frequency:specs.crossover,Q:Math.SQRT1_2}]};
        if(!Number.isFinite(specs?.bass))return null;
        return {label:'Assinatura personalizada',bands:[specs.bass,specs.mid,specs.treble],...(specs.cutoff?{highpass:specs.cutoff}:{})};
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

    const api={STORAGE_KEY,LIBRARY_LIMIT,PX_PER_MM,mm,BASES,CHARACTERS,PAINT_COLORS,INK_COLORS,RING_COLORS,FEET,LED_RING_LIMIT,DECOR_KINDS,DECOR_LIMIT,DECOR_TEXT_MAX,CAPTION_MAX,TEXT_SIZES,TEXT_PX,LOGO_FONTS,LOGO_STYLES,RACK_MATERIALS,SPEAKER_MATERIALS,KNOB_STYLES,BUTTON_STYLES,BUTTON_HARDWARE,BUTTON_SHAPES,POWER_STYLES,SCREEN_KINDS,SCREEN_COLORS,GRILLES,SPEC_FIELDS,
        GRID,SIZE_MIN,SIZE_MAX,SIZE_STEP,materialsFor,widthsFor,heightsFor,driverKinds,defaults,normalize,blockList,styleOf,controlOfKey,layout,cellLimits,snapGuides,freeze,moveBlock,resizeBlock,restyleBlock,relabelBlock,addDecor,updateDecor,removeDecor,freeCells,fittedInputs,fittingWidths,validate,
        ampSpec,phonesSpec,passiveSpec,activeSpec,voicing,character,suggestedLook,newId,readLibrary,writeLibrary};
    if(typeof module!=='undefined'&&module.exports)module.exports=api;else root.EquipmentDesigner=api;
})(globalThis);
