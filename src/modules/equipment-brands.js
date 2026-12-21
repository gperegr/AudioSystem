/* Fictional manufacturers, model families, vector identities and faceplate printing. */
((root,factory)=>{const api=factory();if(typeof module==='object'&&module.exports)module.exports=api;else root.EquipmentBrands=api;})(globalThis,()=>{
    'use strict';
    const lettering=typeof module==='object'&&module.exports?require('./brand-lettering.js'):globalThis.BrandLettering;
    const brands=Object.freeze(Object.fromEntries(Object.entries({
        aurenne:{name:'Aurenne',reference:'ITC Benguiat',letteringSource:'Fraunces',art:'rules',secondary:'#ede3b8',group:'electronics',style:'Serifa clássica condensada entre dois filetes, em creme sobre terracota; referência ITC Benguiat.',tier:'Clássico / hi-fi',accent:'#c9563a',lightInk:'#eee9d6',darkInk:'#292a25',rule:'Letra da função + três algarismos de série: R receiver, I integrado, P pré, T toca-discos, D tape deck, H fones, E EQ, M mixer, X crossover, S seletor, A potência.'},
        veltron:{weight:2.2,name:'Veltron',reference:'Microgramma',letteringSource:'Michroma',art:'tracks',secondary:'#6e88e6',group:'electronics',style:'Caixa baixa larga e quadrada com quatro trilhas curvas em azul, amarelo, vermelho e marrom; referência Microgramma.',tier:'Referência / premium',accent:'#e0482c',lightInk:'#eee9d6',darkInk:'#292a25',rule:'V + plataforma de três algarismos + função: i integrado, p pré, s potência de estado sólido, v válvulas, t toca-discos.'},
        nexora:{name:'Nexora',reference:'Avant Garde',letteringSource:'Urbanist',art:'parallel',secondary:'#f4ecd2',group:'electronics',style:'Geometria circular de Avant Garde com feixes de linhas paralelas entrando e saindo do nome; referência Avant Garde.',tier:'Hi-fi moderno',accent:'#c8673a',lightInk:'#eee9d6',darkInk:'#292a25',rule:'NX + função + patamar da plataforma: I integrado, P pré, R receiver, S streaming, D disco, T toca-discos, H fones, L link, X seletor.'},
        korden:{name:'Korden',reference:'New Zelek',letteringSource:'Black Ops One',art:'speed',secondary:'#4b93e0',group:'electronics',style:'Letras angulares com cortes diagonais e faixas azuis de velocidade; referência New Zelek.',tier:'Profissional / estúdio',accent:'#d2492c',lightInk:'#eee9d6',darkInk:'#292a25',rule:'KR + família: E equalização, M mixagem/matriz, X crossover, P potência/pré, H fones, T toca-discos, L link. Sufixos identificam função ou plataforma, sem alterar especificações.'},
        linholt:{weight:2.2,name:'Linholt',reference:'Microgramma',letteringSource:'Michroma',art:'calibration',secondary:'#d7ae55',group:'electronics',style:'Geometria técnica quadrada com índices de calibração e faixas minerais; referência Microgramma.',tier:'Precisão / utilitário',accent:'#68a6b6',lightInk:'#eee9d6',darkInk:'#292a25',rule:'M medição, G gerador, U interface USB, C conversor, A adaptador. Na linha A, 35 e 63 identificam P2/P10 e R identifica RCA.'},
        bravora:{name:'Bravora',reference:'Verona',letteringSource:'Fraunces',art:'steps',secondary:'#c95663',group:'listening',style:'Serifa macia e encorpada, branca com contorno e sombra pretos, sobre degraus do arco-íris; referência Verona.',tier:'Clássico / musical',accent:'#da963a',lightInk:'#eee9d6',darkInk:'#292a25',rule:'B bookshelf/passiva, A caixa ativa, S subwoofer e H fones. B/O distinguem as grades preta e laranja da mesma série B-30.'},
        soryn:{weight:.8,name:'Soryn',reference:'Star Avenue',letteringSource:'Comfortaa',art:'avenue',secondary:'#d8352e',group:'listening',style:'Caixa baixa circular com sombra marrom deslocada, repetida em amarelo, vermelho, azul e verde; referência Star Avenue.',tier:'Doméstico / design',accent:'#f0b83a',lightInk:'#eee9d6',darkInk:'#292a25',rule:'Form + plataforma. A identifica ativa, C coaxial, S subwoofer e H fone; números distinguem tamanho e posição na linha.'},
        terevon:{name:'Terevon',reference:'Mirage',letteringSource:'Fraunces',art:'frame',secondary:'#eee4c8',group:'listening',style:'Serifa robusta de terminais redondos dentro de um colchete arredondado amarelo; referência Mirage.',tier:'Referência / premium',accent:'#e8cf3a',lightInk:'#eee9d6',darkInk:'#292a25',rule:'Reference + plataforma; H identifica fones dinâmicos, P planar e E eletrostática. A numeração ordena plataformas sem representar watts ou preço.'},
        axiomer:{name:'Axiomer',reference:'Garamond Condensed',letteringSource:'EB Garamond',art:'shadow',secondary:'#ffffff',group:'listening',style:'Garamond condensada em branco com sombra preta dura, sobre azul; referência Garamond Condensed.',tier:'Profissional / monitoramento',accent:'#3a8ad8',lightInk:'#eee9d6',darkInk:'#292a25',rule:'M monitor, S subwoofer, H fones; o número de dois algarismos identifica o patamar da plataforma.'},
        dovara:{name:'Dovara',reference:'Newstar',letteringSource:'Lilita One',art:'echo',secondary:'#e04fb8',group:'listening',style:'Caixa alta robusta em laranja com contorno escuro e ecos menores em magenta, menta e ferrugem; referência Newstar.',tier:'Essencial / acessível',accent:'#e9a540',lightInk:'#eee9d6',darkInk:'#292a25',rule:'D + B caixa, S subwoofer ou H fone + plataforma. A linha 10 é essencial; 20–40 ampliam construção e acabamento.'},
    }).map(([id,brand])=>[id,Object.freeze({...brand,id,mark:lettering[id].compactPath})])));
    const families=Object.freeze({
        aurenne:{axis:'center',zones:['header-center','footer-center'],margin:24,keyRadius:2,description:'Assinatura central, latão champagne, madeira e comandos com aro marfim.'},
        veltron:{axis:'left',zones:['header-left','footer-left'],margin:26,keyRadius:3,description:'Marca à esquerda, vidro fumê, alumínio usinado e comandos cromados.'},
        nexora:{axis:'left',zones:['header-left','footer-left'],margin:24,keyRadius:5,description:'Masthead à esquerda, grafite com filete cobre e teclas baixas arredondadas.'},
        korden:{axis:'left',zones:['header-left','footer-left'],margin:30,keyRadius:1,description:'Faixa de identificação superior esquerda, rack de cantos retos e teclas técnicas.'},
        linholt:{axis:'left',zones:['header-left','footer-left'],margin:24,keyRadius:3,description:'Instrumentos com masthead esquerdo; interfaces com assinatura inferior esquerda e índice ciano.'},
        bravora:{axis:'center',zones:['footer-center','header-center'],margin:18,keyRadius:2,description:'Assinatura no eixo central, moldura de madeira reta e detalhes em cobre.'},
        soryn:{axis:'center',zones:['header-center','footer-center'],margin:18,keyRadius:8,description:'Assinatura centrada, cantos suaves e controles de acabamento acetinado.'},
        terevon:{axis:'center',zones:['header-center','footer-center'],margin:22,keyRadius:4,description:'Assinatura central de pequeno porte, aros prateados e painéis de linhas sóbrias.'},
        axiomer:{axis:'center',zones:['header-center','footer-center'],margin:18,keyRadius:3,description:'Marca central acima dos controles, baffle grafite e pequenos índices em cobre.'},
        dovara:{axis:'left',zones:['header-left','footer-left'],margin:18,keyRadius:5,description:'Assinatura no lado esquerdo, contornos simples e comandos de borracha escura.'},
    });
    const products={};
    const line=(brand,models)=>Object.entries(models).forEach(([type,model])=>products[type]=Object.freeze({brand,model}));
    line('aurenne',{preAurenne220:'P-220',powerAurenne220:'R-220',receiver:'R-780',integratedSilver:'I-740',integratedUtility:'I-420',preClassic:'P-260',headphoneAmp:'H-120',turntableVintage:'T-240',turntableLinear:'T-360',tapeDeck:'D-340',eqVintage:'E-270',mixerVintage:'M-330',crossoverVintage:'X-310',powerVintage:'A-640',rcaSwitchVintage:'S-210',rcaMatrixVintage:'S-340',speakerSwitchVintage:'S-220'});
    line('veltron',{integratedBlue:'V 520i',preGlass:'V 320p',preReference:'V 420p',powerValve:'V 620v',powerBias:'V 720s',turntableBelt:'V 240t'});
    line('nexora',{integratedCompact:'NX-I20',turntableAutomatic:'NX-T60',integratedMinimal:'NX-I60',preControl:'NX-P40',preDisplay:'NX-P60',powerAmp:'NX-R80',streamer:'NX-S40',streamIntegrated:'NX-S90',cdPlayer:'NX-D30',headphoneAmpModern:'NX-H20',btReceiverA:'NX-L10',rcaSwitch:'NX-X10',speakerSwitch:'NX-X20'});
    line('korden',{turntable:'KR-T2',turntableDirect:'KR-T4',eqStudio:'KR-E7',mixer:'KR-M3',crossover:'KR-X3',powerStereo:'KR-P20',powerDual:'KR-P40',headphoneAmp4:'KR-H4',rcaMatrix:'KR-M34',btTransmitterPro:'KR-L2',preamp:'KR-P10',prePrecision:'KR-P60'});
    line('linholt',{benchMeter:'M-20',benchMeterVintage:'M-10',signalGenerator:'G-20',signalGeneratorVintage:'G-10',audioInterface1:'U-10',audioInterface2:'U-20',audioInterface3:'U-30',audioInterface4:'U-40',phonoConverter:'C-P1',speakerConverter:'C-S1',adapterP10P2:'A-635',adapterP2P10:'A-356',adapterP2Rca:'A-35R',adapterP10Rca:'A-63R',adapterRcaP2:'A-R35',adapterRcaP10:'A-R63'});
    line('bravora',{shelfRadiator:'B-70',spkPassiveWood:'B-20',spkPassiveGridBlack:'B-30B',spkPassiveGridOrange:'B-30O',spkActiveMonitor:'A-20',shelfWood:'B-25',subwooferPassiveVintage:'S-30',hpKubaDisco2:'H-20'});
    line('soryn',{spkActiveCompact:'Form 1A',shelfCoax:'Form 2C',floorCoax:'Form 5C',subwooferCube:'Form 8S',subwoofer:'Form 6S',hpMax:'Form H2'});
    line('terevon',{shelfTop:'Reference 3',floorDiamond:'Reference 7',floorFlax:'Reference 6',spkElectrostatic:'Reference E5',hpOpenRing:'Reference H3',hpOpenDome:'Reference H2',hpPlanar:'Reference P4'});
    line('axiomer',{spkActiveBookshelf:'M-40',spkActiveRounded:'M-60',subwooferPro:'S-90',hpStudio:'H-40',hpMonitor:'H-60'});
    line('dovara',{speaker:'D-B10',spkPassiveCarbon:'D-B40',subwooferPassive:'D-S30',headphone:'D-H10',hpClassic:'D-H20'});
    Object.freeze(products);
    const get=type=>products[type]?Object.freeze({...products[type],manufacturer:brands[products[type].brand]}):null;
    const unprinted=type=>type.startsWith('adapter')||type.startsWith('hp')||type==='headphone';
    const name=(type,role)=>{const p=get(type);if(role&&unprinted(type))return role;return p?`${p.manufacturer.name} ${p.model}${role?' · '+role:''}`:role||type;};
    const productNames=new Set(Object.keys(products).map(type=>name(type)));
    const splitName=value=>{const at=value.indexOf(' · ');return at>0&&productNames.has(value.slice(0,at))?{product:value.slice(0,at),role:value.slice(at+3)}:null;};
    // Outlined letters are shaped from vendored OFL fonts that stand in for the
    // reference typefaces; runtime rendering never substitutes or loads fonts.
    // The full logo repeats each reference's composition (echoes, rules,
    // tracks, stripes, frame, shadows); printing on a front is the lettering alone.
    const DARK='#2a1d16';
    function logo(id,markOnly=false,simple=false){
        const b=brands[id];if(!b)return '';
        const data=lettering[id],path=data.path,[bx,by,bw,bh]=data.bounds,right=bx+bw,bottom=by+bh,mid=bx+bw/2;
        const accent='var(--brand-color-1,currentColor)',secondary='var(--brand-color-2,currentColor)';
        const line=(x1,y1,x2,y2,color,width)=>`<path d="M${x1.toFixed(2)} ${y1.toFixed(2)}H${x2.toFixed(2)}" stroke="${color}" stroke-width="${width}" fill="none"/>`;
        const word=(fill,extra='')=>`<path class="brand-wordmark" d="${path}" fill="${fill}" ${extra} stroke-linejoin="round"/>`;
        const outlined=(fill,width=1.3)=>word(fill,`stroke="${DARK}" stroke-width="${width}" paint-order="stroke"`);
        const weight=b.weight||0;
        if(markOnly||simple){
            const viewBox=markOnly?'0 0 48 39':data.bounds.join(' ');
            const content=`<path ${markOnly?'':'class="brand-wordmark" '}d="${markOnly?data.compactPath:path}" fill="currentColor" stroke="currentColor" stroke-width="${weight}" stroke-linejoin="round"/>`;
            return `<svg class="equipment-brand-logo" data-wordmark="${b.name.toUpperCase()}" viewBox="${viewBox}" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" focusable="false">${content}</svg>`;
        }
        let box=[bx-6,by-6,bw+12,bh+12],content='';
        const bold=`stroke="currentColor" stroke-width="${weight}"`;
        if(b.art==='rules'){
            // ITC Benguiat: a short rule over the name and a full rule under it.
            content=line(mid-bw*.3,by-3.2,mid+bw*.3,by-3.2,'currentColor',1.4)+word('currentColor')+line(bx,bottom+3.2,right,bottom+3.2,'currentColor',1.4);
        }else if(b.art==='tracks'){
            // Microgramma: four coloured tracks leave the name at x-height and bend down to the baseline.
            const colors=['#6e88e6','#f0c64c','#e0482c','#9b4a22'],widths=[2.4,2.4,2.4,.9],top=by+bh*.32,step=3,turn=right+bh*.55;
            content=colors.map((color,i)=>{const y=top+(3-i)*step,r=bh*.12+i*step;return `<path d="M${(right+2).toFixed(2)} ${y.toFixed(2)}H${turn.toFixed(2)}A${r.toFixed(2)} ${r.toFixed(2)} 0 0 1 ${(turn+r).toFixed(2)} ${(y+r).toFixed(2)}V${bottom.toFixed(2)}" fill="none" stroke="${color}" stroke-width="${widths[i]}"/>`;}).reverse().join('')+word('currentColor',bold);
            box=[bx-4,by-4,bw+bh*.67+18,bh+8];
        }else if(b.art==='calibration'){
            content=line(bx,bottom+3,right,bottom+3,accent,1.4)+line(bx,bottom+6.5,bx+bw*.7,bottom+6.5,secondary,1.4)+`<path d="M${right-14} ${bottom+5}v4m5-4v4m5-4v4m5-4v4" stroke="${accent}" stroke-width="1"/>`+word('currentColor',bold);
            box=[bx-4,by-4,bw+8,bh+16];
        }else if(b.art==='parallel'){
            // Avant Garde: parallel lines enter from the left low and leave to the right high.
            const n=5,gap=bh*.45/(n-.5);
            for(let i=0;i<n;i++){content+=line(bx-30,by+bh*.55+i*gap,bx-4,by+bh*.55+i*gap,'currentColor',gap*.55);content+=line(right+4,by+i*gap+.5,right+30,by+i*gap+.5,'currentColor',gap*.55);}
            content+=word('currentColor');box=[bx-32,by-4,bw+64,bh+8];
        }else if(b.art==='speed'){
            // New Zelek: thin blue stripes trail the name behind a slanted edge.
            const n=10,gap=bh/n;
            for(let i=0;i<n;i++){const y=by+gap*(i+.5);content+=line(right+2+(n-1-i)*1.4,y,right+44,y,secondary,gap*.45);}
            content+=word('currentColor');box=[bx-4,by-4,bw+52,bh+8];
        }else if(b.art==='steps'){
            // Verona: light letters with a dark outline and shadow over rainbow steps.
            const colors=['#e04a2a','#e8a83a','#42b84a','#3aa9c8','#3f56d8','#9b52d6'],w=bw/4.6;
            content=colors.map((color,i)=>`<rect x="${(bx-8+i*w*.76).toFixed(2)}" y="${(bottom-5+i*3.1).toFixed(2)}" width="${w.toFixed(2)}" height="2.4" fill="${color}" stroke="${DARK}" stroke-width=".7"/>`).join('');
            content+=`<path d="${path}" fill="${DARK}" transform="translate(1.6 1.8)"/>`+outlined('#fbf6e6',1.4);
            box=[bx-10,by-4,bw+16,bh+24];
        }else if(b.art==='avenue'){
            // Star Avenue: rounded colour lettering with a dark offset shadow, repeated in bands.
            const colors=['#f0b83a','#d8352e','#4a90d8','#4aa848'];
            content=colors.map((color,i)=>{const t=`translate(0 ${i*bh*.92}) `;return `<g transform="${t}"><path d="${path}" fill="${DARK}" stroke="${DARK}" stroke-width="${weight}" transform="translate(1.6 1.6)"/><path ${i?'':'class="brand-wordmark" '}d="${path}" fill="${color}" stroke="${color}" stroke-width="${weight}" stroke-linejoin="round"/></g>`;}).join('');
            box=[bx-4,by-4,bw+10,bh*3.76+10];
        }else if(b.art==='frame'){
            // Mirage: a rounded bracket under the name, open where the letters rise out of it.
            const r=4,top=by+bh*.42,x0=bx-5,x1=right+5,y1=bottom+4;
            content=`<path d="M${(bx+bw*.38).toFixed(2)} ${top.toFixed(2)}H${x0+r}A${r} ${r} 0 0 0 ${x0} ${top+r}V${y1-r}A${r} ${r} 0 0 0 ${x0+r} ${y1}H${x1-r}A${r} ${r} 0 0 0 ${x1} ${y1-r}V${top.toFixed(2)}" fill="none" stroke="${accent}" stroke-width="1.4"/>`+word(accent);
            box=[bx-8,by-4,bw+16,bh+12];
        }else if(b.art==='shadow'){
            // Garamond Condensed: white lettering with a hard dark shadow.
            content=`<path d="${path}" fill="${DARK}" transform="translate(1.4 1.6)"/>`+word('#ffffff',`stroke="${DARK}" stroke-width=".5"`);
            box=[bx-4,by-4,bw+10,bh+10];
        }else if(b.art==='echo'){
            // Newstar: smaller outlined echoes stacked below the name.
            const echoes=[[.46,1.42,'#d9622e'],[.6,1.04,'#5fe3a6'],[.78,.6,'#e04fb8']];
            content=echoes.map(([scale,down,color])=>`<g transform="translate(${(mid*(1-scale)).toFixed(2)} ${(by*(1-scale)+bh*down).toFixed(2)}) scale(${scale})"><path d="${path}" fill="${color}" stroke="${DARK}" stroke-width="${(1.3/scale).toFixed(2)}" paint-order="stroke" stroke-linejoin="round"/></g>`).join('')+outlined(accent,1.3);
            box=[bx-4,by-4,bw+8,bh*1.9+10];
        }else content=word('currentColor',bold);
        return `<svg class="equipment-brand-logo" data-wordmark="${b.name.toUpperCase()}" viewBox="${box.map(value=>+value.toFixed(2)).join(' ')}" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" focusable="false">${content}</svg>`;
    }
    const paleFronts=new Set(['headphoneAmp','powerValve','turntableVintage','turntableLinear','receiver','integratedSilver','integratedUtility','preClassic','tapeDeck','eqVintage','mixerVintage','crossoverVintage','powerVintage','rcaSwitchVintage','rcaMatrixVintage','speakerSwitchVintage','signalGeneratorVintage','benchMeterVintage','preReference','preControl','prePrecision','powerBias','audioInterface4','turntableDirect','turntableBelt','spkActiveCompact','floorCoax','shelfTop','hpKubaDisco2']);
    const brassFronts=new Set(['integratedSilver','integratedUtility','preClassic','headphoneAmp','eqVintage','mixerVintage','crossoverVintage','powerVintage','rcaSwitchVintage','rcaMatrixVintage','speakerSwitchVintage']);
    function printFinish(root,type){
        const grille=root.querySelector('.speaker-grille');
        if(grille&&!root.classList.contains('grille-off')&&getComputedStyle(grille).display!=='none')return 'woven';
        if(brassFronts.has(type))return 'brass';
        if(type==='preGlass'||type==='streamIntegrated')return 'glass';
        const listening=get(type).manufacturer.group==='listening';
        if(paleFronts.has(type))return listening?'lacquer-light':type==='turntableBelt'?'wood-etched':'alloy';
        if(listening)return get(type).brand==='bravora'||type==='speaker'?'wood':'lacquer-dark';
        return 'anodized';
    }
    const obstacleSelector='.mixer-rack-handle,.speaker-basic-tweeter,.speaker-basic-woofer,.speaker-basic-terminal,.precision-meter,.ai-output-pair,.linear-io,.sub-oblong-duct,.sub-air-ducts>i,.tower-front-vent,.sp-panel,.sp-terminal,.classic-box-connection,.tower-terminal,[role=slider],.poweramp-screen,.poweramp-meter,.linear-readout,.bias-heatsink,.bias-vent,.stereo-power-vent,.dual-top-vents,.at-pitch,.tt-pitch,button:not(.speaker-grille),input,select,output,.port,.hw-knob,.hw-screw-mount,.integrated-gauge,.extra-vu,.bias-meter,.receiver-radio,.device-display,.custom-pre-screen,.signal-screen,.bench-lcd,.bench-screen,.cd-lcd,.stream-screen,.sp-woofer,.sp-tweeter,.tower-driver,.classic-box-driver,.tower-top-tweeter,.shelf-top-tweeter,.tape-reel,.tape-head-cover,.at-platter,.at-record,.tt-platter,.tt-record,[data-lighting-relief]';
    function badgeElement(type){
        const p=get(type),badge=document.createElement('span');badge.className='equipment-brand-badge';badge.dataset.brandBadge=p.brand;badge.setAttribute('aria-hidden','true');badge.setAttribute('translate','no');
        badge.innerHTML=logo(p.brand,false,true)+'<span class="equipment-brand-model">'+p.model+'</span>';return badge;
    }
    function placeBadge(root,badge,type){
        const p=get(type),width=root.offsetWidth,height=root.offsetHeight,origin=root.getBoundingClientRect(),scale=origin.width/width||1;
        const rect=el=>{const r=el.getBoundingClientRect(),unit=value=>Math.round(value/scale*100)/100;return {x:unit(r.left-origin.left),y:unit(r.top-origin.top),w:unit(r.width),h:unit(r.height)};};
        const visible=el=>{const s=getComputedStyle(el);return s.display!=='none'&&s.visibility!=='hidden'&&el.getBoundingClientRect().width>0&&!el.closest('.equipment-brand-badge,.device-header');};
        const obstacles=[...root.querySelectorAll(obstacleSelector)].filter(visible).map(rect);
        root.querySelectorAll('span,small,strong,b,label,header,text').forEach(el=>{if(!el.childElementCount&&el.textContent.trim()&&visible(el))obstacles.push(rect(el));});
        const speaker=brands[p.brand].group==='listening';
        const surface=type==='streamIntegrated'?root.querySelector('.stream-glass'):type==='powerValve'?root.querySelector('.custom-power-connections'):speaker?root.querySelector('.sp-cab,.classic-box-cab,.tower-cabinet,.bookshelf-cabinet,.electrostatic-frame'):root.querySelector('.poweramp-body,.integrated-face,.custom-pre-face,.custom-power-face,.rack-face,.ai-panel,.phone-amp-face,.selector-face,.matrix-face,.signal-face,.bench-face,.cd-face,.interface-face,.amp4-rack-face,.at-plinth');
        const shape=surface?getComputedStyle(surface):null;
        const area=surface?rect(surface):{x:0,y:0,w:width,h:height};
        const radii=shape?[shape.borderTopLeftRadius,shape.borderTopRightRadius,shape.borderBottomRightRadius,shape.borderBottomLeftRadius].map(value=>Math.min(parseFloat(value)||0,area.w/2,area.h/2)): [0,0,0,0];
        // Printing is on the face, inside its frame, not across a wooden or
        // rounded cabinet rim. Coordinates below are outer-border coordinates.
        const frame=Object.fromEntries(['Left','Top','Right','Bottom'].map(side=>[side.toLowerCase(),shape?parseFloat(shape['border'+side+'Width'])||0:0]));
        const minY=type.startsWith('turntable')?Math.max(area.y,height*.62):area.y+frame.top;
        const insideCurve=(px,py)=>{
            const corners=[[area.x,area.y,1,1],[area.x+area.w,area.y,-1,1],[area.x+area.w,area.y+area.h,-1,-1],[area.x,area.y+area.h,1,-1]];
            return corners.every(([cx,cy,sx,sy],index)=>{const r=radii[index];if(!r||(px-cx)*sx>=r||(py-cy)*sy>=r)return true;return Math.hypot(px-(cx+sx*r),py-(cy+sy*r))<=r-3;});
        };

        const bottomInset=type==='turntableDirect'?14:type.startsWith('turntable')?7:3;
        const free=(x,y,w,h)=>x>=Math.max(5,area.x+frame.left+4)&&y>=Math.max(5,minY+4)&&x+w<=Math.min(width-5,area.x+area.w-frame.right-4)&&y+h<=Math.min(height-5,area.y+area.h-frame.bottom-bottomInset-2)&&[[x,y],[x+w,y],[x,y+h],[x+w,y+h]].every(([px,py])=>insideCurve(px,py))&&!obstacles.some(o=>x<o.x+o.w+4&&x+w>o.x-4&&y<o.y+o.h+4&&y+h>o.y-4);
        const family=families[p.brand];
        // A family has a small set of named print rails. We reduce the lettering
        // before moving to the alternate rail; no search through the panel centre.
        let zones=family.zones;
        if(type.startsWith('audioInterface'))zones=['footer-left','header-left'];
        if(type==='spkElectrostatic')zones=['footer-center','header-center'];
        if(type.startsWith('turntable'))zones=['footer-left','footer-center','footer-right'];
        const variants=width<=260&&height<=115?[[68,12,'word'],[36,16,'mark'],[26,12,'mark']]:[[100,22,'full'],[88,18,'full'],[85,12,'word'],[90,10,'strip'],[70,9,'word'],[36,16,'mark'],[26,12,'mark'],[20,10,'mark']];
        const candidates=[];
        zones.forEach((zone,zoneIndex)=>variants.forEach(([w,h,mode],variantIndex)=>{
            const left=area.x+family.margin,right=area.x+area.w-family.margin-w;
            const targetX=zone.endsWith('left')?left:zone.endsWith('right')?right:area.x+(area.w-w)/2;
            const targetY=zone.startsWith('header')?Math.max(minY,area.y)+8:area.y+area.h-frame.bottom-bottomInset-h-10;
            const xs=[0,-8,8,-16,16,-24,24,-32,32];
            const ys=zone.startsWith('header')?[0,4,8,12,16,20,24,28,32]:[0,-4,-8,-12,-16,-20,-24,-28,-32];
            xs.forEach(dx=>ys.forEach(dy=>{
                const x=targetX+dx,y=targetY+dy;
                if(free(x,y,w,h))candidates.push({x,y,w,h,mode,zone,score:zoneIndex*1000+variantIndex*80+Math.abs(dx)+Math.abs(dy)*1.3});
            }));
        }));
        // Reserved signature areas for models whose functional front layout
        // interrupts the normal rail. These are deliberate, reviewed exceptions.
        const slots={
            integratedCompact:{x:33,y:12,w:104,h:20,mode:'full',zone:'header-left'},
            receiver:{x:(width-100)/2,y:112,w:100,h:18,mode:'full',zone:'connector-center'},
            turntableLinear:{x:185,y:207,w:100,h:18,mode:'full',zone:'footer-left'},
            turntableAutomatic:{x:223,y:132,w:105,h:20,mode:'full',zone:'footer-center'},
            shelfRadiator:{x:103,y:156,w:90,h:14,mode:'full',zone:'header-center'},
            powerValve:{x:130,y:height-43,w:100,h:22,mode:'full',zone:'header-left'},
            powerAmp:{x:30,y:65,w:46,h:10,mode:'word',zone:'power-left'},
            spkActiveRounded:{x:(width-70)/2,y:6,w:70,h:8,mode:'word',zone:'header-center'},
            floorFlax:{x:(width-70)/2,y:9,w:70,h:9,mode:'word',zone:'header-center'},
        };
        if(type==='audioInterface1'||type==='audioInterface3')slots[type]={x:24,y:height-25,w:70,h:12,mode:'word',zone:'footer-left'};
        if(type==='audioInterface4')slots[type]={x:area.x+12,y:area.y+9,w:100,h:22,mode:'full',zone:'header-left'};
        const slot=slots[type];if(slot&&free(slot.x,slot.y,slot.w,slot.h))candidates.push({...slot,score:-1});
        // Compact decks have controls across the entire front: a small signature
        // beside the power key is their explicitly reserved manufacturing mark.
        if(type==='turntableDirect'){
            const x=area.x+48,y=Math.max(minY,area.y)+5;
            if(free(x,y,28,14))candidates.push({x,y,w:28,h:14,mode:'mark',zone:'deck-power-signature',score:-1});
        }
        if(!candidates.length){
            zones.forEach((zone,zoneIndex)=>{
                const w=24,h=12,target=zone.endsWith('left')?area.x+family.margin:area.x+(area.w-w)/2;
                const ys=zone.startsWith('header')?Array.from({length:12},(_,i)=>Math.max(minY,area.y)+5+i*3):Array.from({length:18},(_,i)=>area.y+area.h-bottomInset-h-5-i*3);
                for(const y of ys)for(let x=area.x+8;x<area.x+area.w-w-8;x+=6)if(free(x,y,w,h))candidates.push({x,y,w,h,mode:'mark',zone,score:3000+zoneIndex*1000+Math.abs(x-target)+Math.abs(y-(zone.startsWith('header')?minY:area.y+area.h))*2});
            });
        }
        const choice=candidates.sort((a,b)=>a.score-b.score)[0];
        if(!choice){badge.dataset.placement='unplaced';badge.hidden=true;return;}
        if(['crossover','crossoverVintage','powerVintage','powerStereo','powerDual','prePrecision','preamp','benchMeter','benchMeterVintage','signalGenerator','signalGeneratorVintage'].includes(type)){
            choice.x=(width-choice.w)/2;choice.zone='header-center';
        }
        if(['speakerConverter','phonoConverter'].includes(type)){
            Object.assign(choice,{x:(width-68)/2,y:height-25,w:68,h:12,mode:'word',zone:'footer-center'});
        }
        if(['rcaSwitch','speakerSwitch'].includes(type)){
            Object.assign(choice,{x:24,y:height-34,w:88,h:18,mode:'full',zone:'footer-left'});
        }
        if(type==='rcaSwitch')Object.assign(choice,{w:68,h:12,y:height-25,mode:'word'});
        if(type==='powerDual')choice.y=28;
        if(['powerValve','powerBias'].includes(type))Object.assign(choice,{x:160,y:height-40,w:100,h:22,mode:'full',zone:'footer-left'});
        if(type==='turntableBelt'){choice.x+=34;choice.y+=11;}
        if(type==='spkElectrostatic'){const grille=rect(root.querySelector('.electrostatic-grille'));Object.assign(choice,{x:grille.x+(grille.w-choice.w)/2,y:grille.y+(grille.h-choice.h)/2,zone:'grille-center'});}
        const {x,y,w,h,mode,zone}=choice;
        Object.assign(badge.style,{left:(x-root.clientLeft)+'px',top:(y-root.clientTop)+'px',width:w+'px',height:h+'px'});
        badge.dataset.mode=mode;badge.dataset.zone=zone;
        badge.innerHTML=mode==='mark'?logo(p.brand,true):logo(p.brand,false,true)+(mode==='word'?'':'<span class="equipment-brand-model">'+p.model+'</span>');
        badge.querySelector('svg').setAttribute('preserveAspectRatio',zone.endsWith('left')?'xMinYMid meet':zone.endsWith('right')?'xMaxYMid meet':'xMidYMid meet');
    }

    function mount(root,type,role){
        const p=get(type);if(!p||unprinted(type))return;
        root.dataset.productFamily=p.brand;
        root.dataset.manufacturer=p.manufacturer.name;root.dataset.brand=p.brand;root.dataset.model=p.model;
        root.dataset.brandPrint=printFinish(root,type);
        root.style.setProperty('--equipment-brand-ink',paleFronts.has(type)?p.manufacturer.darkInk:p.manufacturer.lightInk);
        root.style.setProperty('--equipment-brand-light-ink',p.manufacturer.lightInk);
        root.style.setProperty('--equipment-brand-accent',p.manufacturer.accent);
        root.style.setProperty('--brand-color-1',p.manufacturer.accent);
        root.style.setProperty('--brand-color-2',p.manufacturer.secondary);
        root.setAttribute('aria-label',name(type,role));
        const caption=root.querySelector('.device-header>span');if(caption)caption.textContent=name(type,role);
        if(root.querySelector('[data-brand-badge]'))return;
        if(type==='preAurenne220'||type==='powerAurenne220'){
            const printed=root.querySelector(type==='preAurenne220'?'.nameplate .mark':'.plinth b');
            if(printed){printed.dataset.brandBadge='';printed.dataset.placement='heading';printed.dataset.zone='header-left';}
            return;
        }
        const badge=badgeElement(type);
        const heading=type==='preClassic'?root.querySelector('.classic-preamp-heading'):type==='preGlass'?root.querySelector('.glass-pre-heading'):type==='tapeDeck'?root.querySelector('.tape-face>header>strong'):type==='spkActiveCompact'?root.querySelector('.compact-name'):null;
        if(heading){
            if(type==='preGlass')Object.assign(heading.style,{left:'42px',right:'auto',width:'144px'});
            if(type==='tapeDeck')Object.assign(heading.style,{position:'absolute',left:'50%',transform:'translateX(-50%)',top:'10px',width:'140px'});
            const led=heading.querySelector('.device-led');heading.replaceChildren(badge);if(type==='preClassic')badge.innerHTML=logo(p.brand)+'<span class="equipment-brand-model">'+p.model+'</span>';if(led)heading.appendChild(led);badge.dataset.mode=type==='preClassic'||type==='spkActiveCompact'?'full':'strip';badge.dataset.placement='heading';badge.dataset.zone=type==='preClassic'?'header-center':type==='spkActiveCompact'?'footer-center':'header-left';
            if(type==='tapeDeck'){badge.dataset.mode='full';badge.dataset.zone='header-center';}
            Object.assign(badge.style,{position:'relative',width:type==='preClassic'?'160px':type==='spkActiveCompact'?'96px':type==='tapeDeck'?'140px':'112px',height:type==='preClassic'?'32px':type==='spkActiveCompact'?'20px':type==='tapeDeck'?'22px':'12px'});badge.querySelector('svg').setAttribute('preserveAspectRatio',badge.dataset.zone.endsWith('left')?'xMinYMid meet':'xMidYMid meet');return;
        }
        const grille=root.querySelector('.speaker-grille');
        if(grille&&!root.classList.contains('grille-off')&&getComputedStyle(grille).display!=='none'){
            badge.dataset.mode='full';badge.dataset.placement='grille';badge.dataset.zone='footer-center';Object.assign(badge.style,{left:'calc(50% - 46px)',bottom:'6px',width:'92px',height:'20px'});grille.appendChild(badge);return;
        }
        badge.dataset.placement='face';placeBadge(root,badge,type);root.appendChild(badge);
    }
    function catalog(item,type){
        const p=get(type);if(!p||unprinted(type)||item.querySelector('.catalog-product-identity'))return;
        item.dataset.brand=p.manufacturer.name;item.dataset.model=p.model;
        const line=document.createElement('small');line.className='catalog-product-identity';line.setAttribute('translate','no');
        const maker=document.createElement('span');maker.className='catalog-product-maker';maker.textContent=p.manufacturer.name;
        const model=document.createElement('span');model.className='catalog-product-model';model.textContent=p.model;
        line.append(maker,' ',model);item.appendChild(line);
        item.setAttribute('aria-label',name(type,item.querySelector(':scope>span')?.textContent.trim()));
    }
    return Object.freeze({brands,products,get,name,splitName,logo,mount,catalog,unprinted,families});
});
