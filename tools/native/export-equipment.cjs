#!/usr/bin/env node
/* Exports the equipment of the browser edition for the native app.
 *
 * Runs the real application in Chromium, creates every supported device through its own factory and
 * records: ports, the Web Audio graph, how each control changes the state, audio parameters, and
 * full-size frames of every control position. tools/native/pack-equipment.py turns the frames into atlases.
 *
 * Usage: node tools/native/export-equipment.cjs <output-dir> [type ...] [--data-only]
 * --data-only refreshes the descriptions and keeps the pictures of an earlier run.
 */
const fs=require('node:fs'),path=require('node:path');
const {chromium}=require('playwright');
const {startAppServer}=require('../../tests/helpers/static-server.cjs');
const {openPage,SCALE}=require('./browser-lab.cjs');
const out=path.resolve(process.argv[2]||'build/native-equipment');
const only=process.argv.slice(3).filter(value=>!value.startsWith('--')),dataOnly=process.argv.includes('--data-only');
const MARGIN=48,WORKERS=4;
// Equipment whose mechanics are not ported yet. The native app keeps them untouched in opened projects.
const PENDING=new Set(['furnitureCoverflow','hardwareDemo']);

// Buttons that do something once instead of holding a position. The native app performs the named action.
const ACTIONS=[['[data-linear-start]','start'],['[data-linear-stop]','stop'],['[data-linear-lift]','lift'],['[data-linear-cue="-1"]','cueIn'],['[data-linear-cue="1"]','cueOut'],
    ['[data-auto-start]','start'],['[data-auto-stop]','stop'],['[data-auto-lift]','lift'],['[data-direct-reset]','resetPitch'],
    ['[data-tape-back],[data-stream-action="back"]','back'],['[data-tape-stop]','stop'],['[data-tape-forward],[data-stream-action="next"]','forward'],
    ['[data-signal-step][data-direction="-1"]','lower'],['[data-signal-step][data-direction="1"]','raise'],['[data-stream-action="home"]','home']];
const SYMBOLS={start:'play',stop:'stop',lift:'lift',cueIn:'left',cueOut:'right',back:'back',forward:'forward',lidOpen:'lid',resetPitch:'led','tt.stylusLight':'light',lower:'minus',raise:'plus',home:'home',streamMute:'mute'};
// Moving parts are photographed alone and left out of the front. "sprites" move or turn as one piece; "strips" are
// patterns that travel along a rim, photographed at every phase; "hidden" parts are drawn by the app.
const PIVOT_DECK={hidden:['.at-dust-cover'],sprites:[['tube','[data-pivot-tube]'],['head','[data-pivot-head]']],
    strips:[['platter','.at-platter','--tt-strobe-offset',7,14,'.at-record'],['record','.at-record','--tt-record-travel',120,60]]};
const MOTION={
    turntable:PIVOT_DECK,turntableVintage:PIVOT_DECK,turntableDirect:PIVOT_DECK,
    turntableBelt:{...PIVOT_DECK,strips:[['platter','.at-platter','--tt-record-travel',120,60,'.at-record'],PIVOT_DECK.strips[1]]},
    turntableAutomatic:{hidden:['.at-dust-cover','[data-auto-tube]'],sprites:[['head','[data-auto-head]'],['bearing','.at-arm-svg>circle']],
        strips:[['record','.at-record','--tt-record-travel',120,60],['single','.at-record','--tt-record-travel',120,60,'',{autoSize:'7'}]]},
    turntableLinear:{hidden:['.linear-lid'],sprites:[['carriage','[data-linear-carriage]','.linear-pickup'],['pickup','.linear-pickup'],['disc','.linear-disc-size']],strips:[['rim','.linear-rim-motion','pattern',5,20]]},
    tapeDeck:{hidden:['.tape-threading>svg','.tape-winding','.reel-metal','.tape-play-status i'],sprites:[['winding','.reel-0 .tape-winding'],['reel','.reel-0 .reel-metal'],['guides','.tape-guide'],['cover','.tape-head-cover']],strips:[]},
};
// Places that the app draws by itself: [name, selector, stays in the picture].
const AREAS={
    receiver:[['needle','.receiver-vu i'],['gauge','.receiver-vu',true],['dial','.receiver-radio',true],['pointer','.radio-tuning-needle']],
    powerAmp:[['title','.poweramp-screen>strong'],['caption','.poweramp-screen>span'],['bar','.poweramp-meter-channel>div',true],['level','[data-receiver-level]'],['wave','.receiver-fm-animation'],['screen','.poweramp-screen',true]],
    preAurenne220:[['meter','[data-meter]',true],['scales','.scales .ruler',true],['pointer','.pointer'],['stereo','[data-aurenne-lamp=stereo]',true]],
    powerAurenne220:[['fan','.fan-grille',true],['rotor','.fan-rotor'],['lamp','[data-aurenne-fan]',true]],
    benchMeter:[['bar','[data-bench-lcd-bar]',true],['value','[data-bench-lcd-value]'],['clip','[data-bench-clip]'],['spectrum','[data-bench-spectrum]'],['track','.correlation-scale>div',true],['dot','[data-correlation-dot]'],['correlation','[data-correlation-value]']],
    signalGenerator:[['screen','.signal-screen',true],['mode','[data-signal-mode]'],['status','[data-signal-status]'],['frequency','[data-signal-frequency]'],['channel','[data-signal-channel]'],['wave','.signal-waveform'],['sweep','.signal-sweep-track']],
    signalGeneratorVintage:[['screen','.signal-vintage-lcd']],
    streamIntegrated:[['screen','.stream-screen',true],['content','.stream-screen>*'],['cover','.stream-cover img']],
};
AREAS.benchMeterVintage=AREAS.benchMeter;
const LIVE_TEXTS=['[data-cd-title]','[data-cd-time]','[data-cd-duration]','[data-cd-status]','[data-cd-repeat]','[data-linear-rpm]','[data-linear-status]','[data-tape-counter]'].join();

// Runs in the page: isolates one device on a transparent page and describes it.
function prepareDevice({type,motion,liveTexts,places}){
    const app=window.__app;
    app('for(const dev of Object.values(appState.project.devices))deleteDevice(dev)');
    window.__controls=new Map();
    const first=window.__audio.nodes.length,firstEdge=window.__audio.edges.length;
    app(`setCanvasTheme('light');createDevice(${JSON.stringify(type)},100,100,'export')`);
    const dev=app('appState.project.devices.export');window.__dev=dev;
    if(!dev)return null;
    if(!document.getElementById('export-style')){
        const style=document.createElement('style');style.id='export-style';
        style.textContent=`*,*::before,*::after{animation:none!important;transition:none!important;caret-color:transparent!important}
            html,body,body *:not(#export):not(#export *){background:none!important;box-shadow:none!important;backdrop-filter:none!important;filter:none!important}
            body *:not(#export):not(#export *){visibility:hidden!important}
            body *:not(#export):not(#export *)::before,body *:not(#export):not(#export *)::after{display:none!important}
            #export{visibility:visible!important;outline:none!important}
            #export>.contact-shadow{display:none!important}
            #export .export-dynamic,#export .export-solid,#export .export-solid *{visibility:hidden!important}
            #export :is(.integrated-gauges,.integrated-green-window){box-shadow:none!important}
            #export .port[data-type=wire]{box-shadow:none!important;filter:none!important}
            #export.device-type-prePrecision :is(.pre-source-text,.pre-volume-text,.pre-status-text,[data-precision-gain-label]){font-size:7.4px!important;color:#1c211e!important}
            #export.device-type-preReference .equipment-brand-badge{translate:9px 0}
            #export .export-piece{transform:none!important;transition:none!important}
            #export.export-solo,#export.export-solo *{visibility:hidden!important}
            #export.export-solo :is(.export-shown,.export-shown *):not(.export-omitted,.export-omitted *){visibility:visible!important}
            #export.export-solo .linear-rim-pattern *{visibility:visible!important}
            #export .export-ink{color:transparent!important;text-shadow:none!important;-webkit-text-fill-color:transparent!important}`;
        document.head.appendChild(style);
    }
    app('selectDevice(null)');
    app('view.zoom=1;view.x=0;view.y=0;applyView()');
    dev.el.classList.remove('selected','is-selected');
    // Names for the audio nodes reachable from the device object.
    const names={},visited=new Set();
    const walk=(value,name,depth)=>{
        if(!value||typeof value!=='object'||visited.has(value)||depth>5)return;
        if(value instanceof AudioNode){(names[value.__id]||=[]).push(name);return;}
        if(value instanceof Node||ArrayBuffer.isView(value)||value instanceof AudioParam||value instanceof AudioContext)return;
        visited.add(value);
        for(const key of Object.keys(value))if(!['state','el','electricalRoutes'].includes(key)&&typeof value[key]!=='function')walk(value[key],name?name+'.'+key:key,depth+1);
    };
    walk(dev,'',0);
    // outputCircuits and electricalStages are visited after the port map so every alias is listed.
    const nodes=window.__audio.nodes.slice(first).map(({id,kind,node,params,b,a})=>{
        const entry={id:id-first,kind,params:{...params}};
        if(names[id])entry.names=names[id];
        if(kind==='biquad')entry.type=node.type;
        if(kind==='iir')Object.assign(entry,{b,a});
        if(kind==='shaper'){entry.oversample=node.oversample;}
        if(kind==='merger'||kind==='splitter')entry.channels=kind==='merger'?node.numberOfInputs:node.numberOfOutputs;
        return entry;
    });
    const masterId=app('appState.audio.masterGain').__id;
    const edges=window.__audio.edges.slice(firstEdge).filter(([from,to])=>from>=first&&(to>=first||to===masterId)).map(([from,to,output,input])=>[from-first,to===masterId?-1:to-first,output,input]);
    // Gains created inside closures are named by their place in the routing.
    const byName=name=>nodes.find(node=>node.names?.includes(name)),label=(id,name)=>{const node=nodes[id];if(node)(node.names||=[]).push(name);};
    const fan=(from,prefix)=>from&&edges.filter(edge=>edge[0]===from.id&&nodes[edge[1]]?.kind==='gain').slice(0,2).forEach((edge,output)=>label(edge[1],prefix+output));
    if(app('CUSTOM_PREAMPS')[type])for(const input of [0,1])fan(byName(`integratedFilters.${input}.volume`),`matrix.${input}.`);
    if(type==='integratedUtility')for(const [input,channel] of ['L','R'].entries())fan(byName('nodes.in'+channel),`matrix.${input}.`);
    const probe=(code,name,param,value)=>{
        const before=window.__audio.nodes.slice(first).map(node=>node.params[param]);app(`(dev=>{${code}})(appState.project.devices.export)`);
        window.__audio.nodes.slice(first).forEach((node,id)=>{if(node.params[param]===value&&before[id]!==value)label(id,name);});
    };
    for(const channel of ['L','R'])if(dev.setChannelGain){probe(`dev.setChannelGain('${channel}',.3)`,'channelGain.'+channel,'gain',.3);app(`appState.project.devices.export.setChannelGain('${channel}',.5)`);}
    if('subLevel' in dev.state){probe('dev.state.subLevel=.37;dev.applyIntegrated()','subLevel','gain',.37);dev.state.subLevel=.8;dev.applyIntegrated();}
    if('subFrequency' in dev.state){probe('dev.state.subFrequency=141;dev.applyIntegrated()','subFrequency','frequency',141);dev.state.subFrequency=80;dev.applyIntegrated();}
    if(dev.setEqLevel){probe('dev.setEqLevel(.31)','eqLevel','gain',.31);dev.setEqLevel(1);}
    if(dev.updateMatrix){
        for(const input of [2,3,1]){dev.state.matrixInput=input;probe('dev.updateMatrix()','matrixIn.'+input,'gain',1);}
        for(const output of [2,3,4]){dev.state.matrixOutputs=[true,false,false,false];dev.updateMatrix();dev.state.matrixOutputs[output-1]=true;probe('dev.updateMatrix()','matrixOut.'+output,'gain',1);}
        dev.state.matrixOutputs=[false,false,false,false];dev.updateMatrix();dev.state.matrixOutputs=[true,false,false,false];probe('dev.updateMatrix()','matrixOut.1','gain',1);
    }
    if(dev.setOutputMode)for(const node of nodes){
        if(node.kind!=='biquad'||node.params.frequency!==120)continue;
        const next=id=>edges.find(edge=>edge[0]===id)[1];
        label(node.id,'phonoLow');label(next(node.id),'phonoHigh');label(next(next(node.id)),'phonoLevel');
    }
    window.__first=first;
    // Curves are stored as the formula that produced them.
    const voicing=dev.amplificationProfile,same=(a,b)=>a&&b&&a.length===b.length&&[0,511,1500,2048,2300,3000,4096].every(i=>Math.abs(a[i]-b[i])<1e-6);
    window.__audio.nodes.slice(first).forEach(({kind,node},id)=>{
        if(kind!=='shaper')return;
        const limit=[1.35,1.4,2].find(value=>same(node.curve,app(`electricalLimitCurve(${value})`)));
        nodes[id].shape=limit?{limit}:voicing&&same(node.curve,app('modelSaturationCurve')(voicing))?{drive:voicing.drive,asymmetry:voicing.asymmetry||0}:null;
        if(!nodes[id].shape){const load=[...(dev.electricalStages||[])].find(stage=>stage.shaper===node);nodes[id].shape=load||(dev.outputCircuits||[]).some(circuit=>circuit.paths.some(path=>path.shaper===node))?{limit:2}:null;}
        if(!nodes[id].shape)throw new Error('unknown shaper curve');
    });
    const local=node=>node?node.__id-first:null;
    const circuits=(dev.outputCircuits||[]).map(circuit=>({ports:circuit.ports.map(port=>port.dataset.node),paths:circuit.paths.map(path=>({channel:path.channel||'',gain:local(path.loadGain),shaper:local(path.shaper),meter:local(path.analyzer)}))}));
    const stages=(dev.electricalStages||[]).map(stage=>({channel:stage.channel,shaper:local(stage.shaper),gate:local(stage.gate),meter:local(stage.analyzer)}));
    const origin=dev.el.getBoundingClientRect(),rect=node=>{const r=node.getBoundingClientRect();return [r.left-origin.left,r.top-origin.top,r.width,r.height].map(value=>Math.round(value*100)/100);};
    const ports=[...dev.el.querySelectorAll('.port')].map(port=>({type:port.dataset.type,io:port.dataset.io,node:port.dataset.node,audio:dev.nodes[port.dataset.node]?.__id-first,channel:port.dataset.channel||'',role:port.dataset.role||'',signal:port.dataset.signal||'',group:port.dataset.portGroup||'',title:port.title||'',rect:rect(port)}));
    const pairing=dev.nodes.btOut||dev.nodes.btIn||(app('BT_HP_TYPES').has(type)?dev.nodes.in:null);
    const needles=[...dev.el.querySelectorAll('[data-integrated-needle],[data-bias-needle],[data-precision-needle],[data-live-vu]')].map(needle=>{
        const svg=needle.ownerSVGElement,matrix=needle.parentElement.getScreenCTM?.()||svg.getScreenCTM(),line=needle.querySelector('line,path')||needle,transform=(needle.getAttribute('transform')||'').match(/rotate\(([-\d.]+)[ ,]+([\d.]+)[ ,]+([\d.]+)/);
        const pivot=transform?[Number(transform[2]),Number(transform[3])]:[0,0],place=([x,y])=>[matrix.a*x+matrix.c*y+matrix.e-origin.left,matrix.b*x+matrix.d*y+matrix.f-origin.top].map(value=>Math.round(value*100)/100);
        needle.classList.add('export-dynamic');
        const box=needle.getBBox();
        const style=getComputedStyle(line);
        return {pivot:place(pivot),tip:place([pivot[0],box.y]),width:Number.parseFloat(style.strokeWidth)*matrix.a||1,color:style.stroke==='none'?style.fill:style.stroke,index:Number(needle.dataset.integratedNeedle??needle.dataset.precisionNeedle??needle.dataset.liveVu??0),clip:rect(svg)};
    });
    const texts=[...dev.el.querySelectorAll(liveTexts)].map(node=>{
        const style=getComputedStyle(node),entry={key:Object.keys(node.dataset)[0],rect:rect(node.dataset.cdTitle!==undefined?node.parentElement:node),size:Number.parseFloat(style.fontSize),weight:style.fontWeight,family:style.fontFamily,color:style.color,align:style.textAlign};
        node.classList.add('export-dynamic');return entry;
    });
    if(type==='preAurenne220'){ // The scale without its needle, whatever the meters read later.
        const panel=window.Aurenne220Panel,scale=canvas=>panel.drawMeter(canvas,NaN);
        window.Aurenne220Panel={...panel,drawMeter:scale};
        dev.el.querySelectorAll('[data-meter]').forEach(scale);
    }
    const areas=places.flatMap(([name,selector,stays])=>[...dev.el.querySelectorAll(selector)].map(node=>{
        const style=getComputedStyle(node),area={name,rect:rect(node),size:Number.parseFloat(style.fontSize),color:style.color,align:style.textAlign};
        if(!stays)node.classList.add('export-dynamic');return area;
    }));
    const pieces=[];
    if(motion){
        const add=(name,selector,omitted,extra)=>{
            const nodes=[...dev.el.querySelectorAll(selector)];if(!nodes.length)throw new Error('missing part '+selector);
            nodes.forEach(node=>node.classList.add('export-piece'));
            const boxes=nodes.map(rect).filter(box=>box[2]&&box[3]),left=Math.floor(Math.min(...boxes.map(box=>box[0])))-6,top=Math.floor(Math.min(...boxes.map(box=>box[1])))-6;
            pieces.push({name,selector,omitted,rect:[left,top,Math.ceil(Math.max(...boxes.map(box=>box[0]+box[2])))+6-left,Math.ceil(Math.max(...boxes.map(box=>box[1]+box[3])))+6-top],...extra});
        };
        motion.sprites.forEach(([name,selector,omitted])=>add(name,selector,omitted));
        for(const [name,selector,property,period,count,omitted,data] of motion.strips){
            const before={...dev.el.dataset};Object.assign(dev.el.dataset,data);add(name,selector,omitted,{property,period,count,data});
            for(const key of Object.keys(data||{}))if(key in before)dev.el.dataset[key]=before[key];else delete dev.el.dataset[key];
        }
        [...motion.hidden,...pieces.map(piece=>piece.selector)].forEach(selector=>dev.el.querySelectorAll(selector).forEach(node=>node.classList.add('export-dynamic')));
    }
    // The arm of a deck is described in the coordinates of its drawing.
    const arm=dev.pivotArtwork,drawing=dev.el.querySelector('.at-arm-svg'),frame=drawing?.getScreenCTM();
    const mechanism=frame&&{matrix:[frame.a,frame.d,frame.e-origin.left,frame.f-origin.top],...(arm?Object.fromEntries(['pivotX','pivotY','endX','endY','tipX','tipY','restX','restY','contactY','leadIn','leadOut'].map(key=>[key,arm[key]])):{contactY:app('turntableRecordGeometry')(drawing,dev.el.querySelector('[data-tt="record"]')).top-16})};
    const lid=dev.el.querySelector('.at-lid-scene,.linear-lid-scene'),lidStyle=lid&&getComputedStyle(dev.el.querySelector('.at-cover-front,.linear-cover-front')),lidRoof=lid&&getComputedStyle(dev.el.querySelector('.at-cover-roof,.linear-cover-roof'));
    const cover=lid&&{hinge:rect(lid),height:Number.parseFloat(lidStyle.height),depth:Number.parseFloat(lidRoof.height)};
    const state=()=>({...JSON.parse(JSON.stringify(dev.state)),powered:dev.powered,selectedSource:dev.selectedSource??null,grilleOff:dev.el.classList.contains('grille-off')});
    window.__state=state;
    const leds=[...dev.el.querySelectorAll('[data-meter] i,[data-dual-led],[data-utility-led],[data-pre-level]')].map(node=>{
        const meter=node.closest('[data-meter]'),siblings=meter?[...meter.children]:[];
        const key=meter?'meter':node.dataset.dualLed!==undefined?'dual':node.dataset.utilityLed!==undefined?'watts':'level';
        return {key,channel:meter?(meter.dataset.meter==='R'?1:0):Number(node.dataset.dualLed??node.dataset.preLevel??0),index:meter?siblings.length-1-siblings.indexOf(node):Number(node.dataset.utilityLed??0),
            rect:rect(key==='level'?node.parentElement:node),color:node.style.getPropertyValue('--led-color')||getComputedStyle(node).getPropertyValue('--led-color')||getComputedStyle(node).backgroundColor};
    });
    const pairButton=dev.el.querySelector('.btn-bt-pair'),parts=[...dev.el.querySelectorAll('.furniture-part')].map(rect);
    return {type,areas,pieces,mechanism:mechanism||null,cover:cover||null,leds,pair:pairButton?rect(pairButton):null,parts,size:[dev.el.offsetWidth,dev.el.offsetHeight],state:state(),ports,audio:{nodes,edges,circuits,stages,pairing:pairing?pairing.__id-first:null},needles,texts};
}

// Runs in the page: finds which state path every control owns.
function describeControls(actions){
    const dev=window.__dev,origin=dev.el.getBoundingClientRect(),snapshot=window.__state;
    const flat=(value,prefix='',into={})=>{for(const [key,item] of Object.entries(value)){if(item&&typeof item==='object')flat(item,prefix+key+'.',into);else into[prefix+key]=item;}return into;};
    const diff=(before,after)=>Object.entries(flat(after)).filter(([key,value])=>flat(before)[key]!==value).map(([key,value])=>({path:key,value}));
    const box=node=>{const r=node.getBoundingClientRect();return [r.left-origin.left,r.top-origin.top,r.width,r.height].map(value=>Math.round(value*100)/100);};
    const shown=node=>{const r=node.getBoundingClientRect();return r.width>1&&r.height>1&&!node.closest('[hidden]');};
    const label=node=>node.getAttribute('aria-label')||node.title||node.textContent.trim();
    const controls=[];window.__drive=[];window.__nodes=[];
    const knobs=[...window.__controls].filter(([node])=>dev.el.contains(node)&&shown(node));
    for(const [node,control] of knobs){
        const start=control.get(),before=snapshot();control.set(start===control.max?control.min:control.max);
        const change=diff(before,snapshot()).filter(item=>typeof item.value==='number');control.set(start);
        if(!change.length)continue;
        const trim=change.find(item=>item.path.includes('trim')),own=trim||change.find(item=>!item.path.endsWith('radioStation'))||change[0],track=node.querySelector('.at-pitch-track'),slot=track&&box(track);
        const percent=dev.type==='streamIntegrated'&&own.path==='volume'; // Turned in percent, kept as a share.
        const range=trim?{min:-1,max:1,step:.02}:percent?{min:0,max:1,step:.1}:{min:control.min,max:control.max,step:control.step};
        controls.push({kind:slot?'fader':control.kind==='linear'?'slider':'knob',path:own.path,...range,label:label(node),rect:slot?[slot[0]-10,slot[1]-5,slot[2]+20,slot[3]+10]:box(node)});
        window.__drive.push(value=>control.set(trim?value*3:percent?value*100:own.path.startsWith('aurenne220.')?Math.round(value/control.step)*control.step:value));window.__nodes.push(node);
    }
    for(const node of dev.el.querySelectorAll('input[type=range]')){
        if(!shown(node)||window.__controls.has(node))continue;
        const send=value=>{node.value=String(value);node.dispatchEvent(new Event('input',{bubbles:true}));},start=Number(node.value),before=snapshot();
        send(start===Number(node.max)?node.min:node.max);const change=diff(before,snapshot());send(start);
        if(!change.length)continue;
        controls.push({kind:'fader',path:change[0].path,min:Number(node.min),max:Number(node.max),step:Number(node.step)||1,label:label(node),rect:box(node)});window.__drive.push(send);window.__nodes.push(node);
    }
    const act=node=>actions.find(([selector])=>node.matches(selector));
    for(const node of dev.el.querySelectorAll('button')){
        const action=act(node);if(!action)continue;
        controls.push({kind:'action',path:action[1],label:label(node),rect:box(node)});window.__drive.push(()=>{});window.__nodes.push(node);
    }
    const buttons=[...dev.el.querySelectorAll('button,.speaker-grille,.grille-restore')].filter(node=>!window.__controls.has(node)&&!node.matches('.btn-bt-pair')&&!act(node));
    const press=node=>node.dispatchEvent(new MouseEvent('click',{bubbles:true,cancelable:true}));
    const found=[];
    for(const node of buttons){
        if(!shown(node)&&!node.matches('.grille-restore')||node.closest('.stream-screen'))continue;
        const zero=snapshot();press(node);const one=diff(zero,snapshot());
        if(!one.length){found.push({node,change:null});continue;}
        const between=snapshot();press(node);const two=diff(between,snapshot()),main=one.find(item=>item.path!=='volume')||one[0];
        const values=[main.value];
        if(two.length){for(let i=0;i<4&&values.at(-1)!==flat(zero)[main.path];i++){values.push(flat(snapshot())[main.path]);if(values.at(-1)!==flat(zero)[main.path])press(node);}}
        found.push({node,change:main,values,cycles:two.length>0,initial:flat(zero)[main.path]});
    }
    // A radio button that was already selected shows no change; its siblings reveal the path.
    for(const item of found)if(!item.change){
        const sibling=found.find(other=>other.change&&!other.cycles&&other.node.classList[0]===item.node.classList[0]&&other.node.closest('section')===item.node.closest('section'));
        if(!sibling)continue;press(sibling.node);const before=snapshot();press(item.node);const change=diff(before,snapshot());
        if(change.length){item.change=change[0];item.values=[change[0].value];item.initial=change[0].value;}
    }
    for(const item of found){
        if(!item.change)continue;
        const power=item.node.matches('.power-btn'),grille=item.node.matches('.speaker-grille,.grille-restore');
        controls.push({kind:item.cycles?'cycle':'select',path:power?'powered':grille?'grilleOff':item.change.path,values:[...new Set((item.cycles?[item.initial,...item.values]:item.values).map(value=>value??false))],label:label(item.node),rect:box(item.node)});
        window.__drive.push(()=>press(item.node));window.__nodes.push(item.node);
    }
    window.__flat=()=>flat(snapshot());
    if(dev.state.material){controls.push({kind:'option',path:'material',values:Object.keys(window.__app('furnitureMaterialsFor')(dev.type)),label:'Material',rect:null});window.__nodes.push(null);window.__drive.push(value=>{dev.state.material=value;dev.el.dataset.material=value;});}
    return {controls,state:snapshot()};
}

// Runs in the page: lists the keys, knobs and sockets that the native app models in three dimensions and the
// lettering that it sets in its own type, and takes both out of the pictures.
function liftHardware({controls,symbols}){
    const dev=window.__dev,origin=dev.el.getBoundingClientRect();
    const box=node=>{const r=node.getBoundingClientRect();return [r.left-origin.left,r.top-origin.top,r.width,r.height].map(value=>Math.round(value*100)/100);};
    const shape=node=>node.matches('input')?'fader':node.matches('.hw-knob,[data-aurenne-knob]')?'knob':node.matches('.power-rocker-switch')?'rocker':node.matches('.hw-slide-power')?'slide':node.matches('.lever-slot,.hw-chrome-lever,.hw-industrial-toggle')?'lever':'key';
    const hardware=[],solids=[];
    for(const node of new Set([...dev.el.querySelectorAll('button,input[type=range]'),...[...window.__controls.keys()].filter(node=>dev.el.contains(node))])){
        const rect=box(node);
        if(rect[2]<2||rect[3]<2||node.matches('.cd-tray,.speaker-grille,.grille-restore,[data-stream-volume]')||node.closest('.stream-screen')||node.closest('[hidden]'))continue;
        const index=window.__nodes.indexOf(node),track=node.querySelector('.at-pitch-track,.hw-selector-track');
        if(track&&index>=0){ // Only the handle and its slot are modelled; the plate and its lettering stay.
            const slot=box(track),fader=track.matches('.at-pitch-track');
            hardware.push({shape:fader?'fader':'slide',rect:fader?[slot[0]-5,slot[1]-3,slot[2]+10,slot[3]+6]:[slot[0],slot[1]-2,slot[2],slot[3]+4],control:index,pair:false,legend:'',icon:'',round:false,across:!fader});
            solids.push(...node.querySelectorAll('.at-pitch-track,.at-pitch-cap,.at-pitch-mid,.hw-selector-track'));continue;
        }
        const pair=node.matches('.btn-bt-pair'),path=controls[index]?.path,worded=dev.type==='turntableLinear'&&/^[\dA-Z][^/]+$/.test(node.textContent.trim()),symbol=worded?'':dev.type==='tapeDeck'&&{back:'rewind',forward:'wind'}[path]?{back:'rewind',forward:'wind'}[path]:/^(turntable|tapeDeck|streamIntegrated|signalGenerator)/.test(dev.type)?symbols[path]||(path==='playing'?(dev.type.startsWith('turntable')?'led':dev.type.startsWith('signal')?'transport':'play'):''):'',legend=((node.querySelector('.hw-mechanical-key-legend,.hw-plunger-legend,.hw-button-sizer')||(worded?node:null))?.textContent||'').trim();
        hardware.push({shape:shape(node),rect,control:pair?-1:window.__nodes.indexOf(node),pair,legend:!symbol&&/[A-Z\d]/i.test(legend)?legend:'',
            icon:symbol?symbol:/^audioInterface/.test(dev.type)?'usb':pair&&!/[A-Z]/i.test(legend)?'bluetooth':node.matches('.hw-source-transport')?'transport':node.matches('.power-btn')&&shape(node)==='key'?'power':'',
            round:node.matches('.hw-round-key'),across:node.dataset.rockerAxis==='horizontal'||rect[2]>rect[3]});
        solids.push(node);
    }
    if(!dev.type.startsWith('adapter'))for(const port of dev.el.querySelectorAll('.port:not([data-type=wire])')){hardware.push({shape:'jack',rect:box(port),control:-1,socket:port.dataset.type});solids.push(port);}
    // Record spines and furniture keep their painted lettering.
    if(/^(furniture|cdCollection)/.test(dev.type))return {hardware:[],labels:[],badge:null};
    // The word under these switches of the Aurenne follows their position.
    const changing=node=>{const key=node.matches('.control-detail')&&node.previousElementSibling?.dataset.aurenneSwitch;return key==='power'?'powered':key&&!['muted','subsonic','highFilter','mono'].includes(key)?'aurenne220.'+key:'';};
    const labels=[],walker=document.createTreeWalker(dev.el,NodeFilter.SHOW_TEXT),inks=new Set();
    for(let node;(node=walker.nextNode());){
        const text=node.textContent.replace(/\s+/g,' ').trim(),parent=node.parentElement,style=getComputedStyle(parent);
        if(!text||style.visibility==='hidden'||solids.some(solid=>solid.contains(parent))||parent.closest('svg,.export-dynamic,.pre-source-text,.pre-volume-text,.pre-status-text,[data-precision-gain-label]'))continue;
        const display=parent.closest('[class*=lcd],[class*=screen],[class*=display]:not(.integrated-face)');if(display&&display!==dev.el&&dev.el.contains(display))continue;
        const range=document.createRange();range.selectNodeContents(node);
        const r=range.getBoundingClientRect();
        if(r.width<1||r.right<origin.left||r.top<origin.top-2||r.left>origin.right||r.top>origin.bottom)continue;
        // Lettering behind a removable grille shows only without it, and lettering on the grille leaves with it.
        const cover=dev.el.querySelector('.speaker-grille'),c=cover?.getBoundingClientRect(),x=(r.left+r.right)/2,y=(r.top+r.bottom)/2;
        const grille=!cover?'':cover.contains(parent)?'on':x>c.left&&x<c.right&&y>c.top&&y<c.bottom?'behind':'';
        const spacing=Number.parseFloat(style.letterSpacing)||0;
        labels.push({grille,text:style.textTransform==='uppercase'?text.toUpperCase():text,rect:[r.left-origin.left,r.top-origin.top,r.width-spacing,r.height].map(value=>Math.round(value*100)/100),lines:range.getClientRects().length,
            size:Number.parseFloat(style.fontSize),weight:Number(style.fontWeight),color:style.color,family:style.fontFamily.split(',')[0].replaceAll('"',''),model:parent.matches('.equipment-brand-model'),path:changing(parent),from:parent.className||parent.parentElement.className});
        inks.add(parent);
    }
    solids.forEach(node=>node.classList.add('export-solid'));inks.forEach(node=>node.classList.add('export-ink'));
    const badge=dev.el.querySelector('.equipment-brand-badge');
    return {hardware,labels,badge:badge&&box(badge)};
}
// Runs in the page: everything on the front except the modelled controls.
const printed=()=>{const copy=window.__dev.el.cloneNode(true);copy.querySelectorAll('.export-solid').forEach(node=>node.remove());copy.className='';return copy.outerHTML;};
const parameters=()=>window.__audio.nodes.slice(window.__first).map(node=>({...node.params}));

async function exportType(page,type){
    const dir=path.join(out,type);fs.mkdirSync(dir,{recursive:true});
    const device=await page.evaluate(prepareDevice,{type,motion:MOTION[type],liveTexts:LIVE_TEXTS,places:AREAS[type]||[]});
    if(!device)throw new Error('device was not created');
    await page.waitForTimeout(150);
    await page.evaluate(()=>window.__app("selectDevice(null)"));
    const {controls,state}=await page.evaluate(describeControls,ACTIONS);
    if(type.startsWith('signalGenerator'))Object.assign(state,await page.evaluate(()=>{const settings={signalMode:'sine',signalFrequency:1000,signalLevel:2,signalChannel:'both',sweepSeconds:20};for(const [key,value] of Object.entries(settings))window.__app('setSignalGeneratorSetting')(window.__dev,key,value);return settings;}));
    Object.assign(device,{controls,initial:state},await page.evaluate(liftHardware,{controls,symbols:SYMBOLS}));
    const at=await page.evaluate(()=>{const r=window.__dev.el.getBoundingClientRect();return [r.left,r.top];});
    const clip={x:at[0]-MARGIN,y:at[1]-MARGIN,width:device.size[0]+MARGIN*2,height:device.size[1]+MARGIN*2};
    const shot=async name=>{if(dataOnly)return;await page.evaluate(()=>{document.activeElement?.blur();window.__dev.el.classList.remove('selected','is-selected');});await page.screenshot({path:path.join(dir,name+'.png'),clip,omitBackground:true});};
    const drive=(index,value)=>page.evaluate(([index,value])=>window.__drive[index](value),[index,value]);
    const read=()=>page.evaluate(()=>window.__flat());
    const frames=[],cases=[];
    await shot('on');
    // Moving parts, each one alone.
    const pieces=[];
    await page.emulateMedia({reducedMotion:'no-preference'});
    await page.evaluate(()=>{const dev=window.__dev;if(dev.state.tt){dev.state.tt.running=false;dev.platterSpeed=0;}});
    for(const {name,selector,omitted,rect,property,period,count=1,data} of device.pieces){
        const files=[];
        await page.evaluate(([selector,omitted,data])=>{const {el}=window.__dev;el.classList.add('export-solo');Object.assign(el.dataset,data);el.querySelectorAll(selector).forEach(node=>{node.classList.add('export-shown');node.classList.remove('export-dynamic');});if(omitted)el.querySelectorAll(omitted).forEach(node=>node.classList.add('export-omitted'));},[selector,omitted,data]);
        for(let phase=0;phase<count;phase++){
            if(property==='pattern')await page.evaluate(offset=>window.__dev.el.querySelector('.linear-rim-pattern').setAttribute('patternTransform',`translate(${offset} 0)`),phase*period/count);
            else if(property)await page.evaluate(([property,offset])=>window.__dev.el.style.setProperty(property,offset+'px'),[property,phase*period/count]);
            const file=`part-${name}-${phase}`;files.push(file);
            if(!dataOnly)await page.screenshot({path:path.join(dir,file+'.png'),clip:{x:at[0]+rect[0],y:at[1]+rect[1],width:rect[2],height:rect[3]},omitBackground:true});
        }
        await page.evaluate(([selector,property])=>{const {el}=window.__dev;el.classList.remove('export-solo');if(property)el.style.removeProperty(property);el.querySelectorAll(selector).forEach(node=>{node.classList.remove('export-shown');node.classList.add('export-dynamic');});el.querySelectorAll('.export-omitted').forEach(node=>node.classList.remove('export-omitted'));},[selector,property]);
        if(data)await page.evaluate(()=>window.__dev.refreshTurntable());
        pieces.push({name,rect,files});
    }
    device.pieces=pieces;
    await page.emulateMedia({reducedMotion:'reduce'});
    const keep=async()=>cases.push({state:await page.evaluate(()=>window.__state()),params:await page.evaluate(parameters)});
    await keep();
    const power=controls.findIndex(control=>control.path==='powered');
    const visited=new Set();
    const capture=async suffix=>{
        const resting=await page.evaluate(printed);
        for(let index=0;index<controls.length;index++){
            const control=controls[index];if(['powered','playing','lidOpen','tt.running'].includes(control.path)&&(control.path==='powered'||type.startsWith('turntable')||type==='tapeDeck')||control.kind==='action'||control.path==='tt.pitch')continue;
            if(control.kind==='option'){
                const before=(await read())[control.path];
                for(const value of control.values){const name=`${suffix}-${control.path}-${value}`;await drive(index,value);await shot(name);frames.push({file:name,power:suffix,path:control.path,value});}
                await drive(index,before);
            }else if(control.kind==='select'||control.kind==='cycle'){
                const values=control.kind==='cycle'?control.values:control.values;
                const before=(await read())[control.path];
                for(const value of values){
                    for(let i=0;i<values.length+1&&((await read())[control.path]??false)!==value;i++)await drive(index);
                    const name=`${suffix}-${control.path}-${value}`;if(visited.has(name))continue;visited.add(name);
                    await shot(name);frames.push({file:name,power:suffix,path:control.path,value});if(suffix==='on')await keep();
                }
                const back=controls.findIndex(other=>other.path===control.path&&other.values?.includes(before));
                for(let i=0;i<5&&(await read())[control.path]!==before;i++)await drive(back);
            }else{
                const before=(await read())[control.path],count=control.kind==='knob'?Math.min(10,Math.round((control.max-control.min)/control.step)):20;
                for(let i=0;i<=count;i++){
                    await drive(index,control.min+(control.max-control.min)*i/count);const value=(await read())[control.path],name=`${suffix}-${control.path}-${i}`;
                    // A knob that changes nothing but itself needs no picture, because the app models it.
                    const changed=await page.evaluate(printed)!==resting;if(changed)await shot(name);
                    frames.push({file:changed?name:suffix,power:suffix,path:control.path,value});if(suffix==='on')await keep();
                }
                await drive(index,before);
            }
        }
    };
    await capture('on');
    if(power>=0){await drive(power);await shot('off');await keep();await capture('off');}
    // Settings that exist only in the properties panel.
    if(power>=0)await drive(power);
    for(const code of ["dev.setChannelGain?.('L',.2)","dev.setChannelGain?.('R',.9)","if('subLevel' in dev.state){dev.state.subLevel=.3;dev.applyIntegrated();}","if('subFrequency' in dev.state){dev.state.subFrequency=140;dev.applyIntegrated();}","dev.setEqLevel?.(.4)"]){
        await page.evaluate(code=>window.__app(`(dev=>{${code}})(appState.project.devices.export)`),code);await keep();
    }
    fs.writeFileSync(path.join(dir,'device.json'),JSON.stringify({...device,margin:MARGIN,scale:SCALE,frames}));
    fs.writeFileSync(path.join(dir,'cases.json'),JSON.stringify(cases));
    return frames.length;
}

// Catalog labels, icons, electrical tables and texts come from the running application too.
function describeCatalog(){
    const app=window.__app,plain=code=>JSON.parse(JSON.stringify(app(code)));
    const items=[...document.querySelectorAll('.catalog-item[data-template]')].map(item=>({type:item.dataset.template,category:item.dataset.catalogCategory,icon:item.querySelector('svg')?.outerHTML||'',text:item.innerText}));
    const set=name=>[...app(name)];
    const names=plain('DEVICE_NAMES');
    const palettes={};
    const readPalette=(key,name)=>{
        document.documentElement.dataset.uiPalette=name;const style=getComputedStyle(document.documentElement);
        palettes[key]=Object.fromEntries(['top','side','panel','control','hover','active','border','text','secondary','muted','accent'].map(token=>[token,style.getPropertyValue('--ui-'+token).trim()]));
    };
    for(const room of ['studioIllustrated','listeningIllustrated','loftIllustrated'])for(const time of ['dawn','dusk','night'])readPalette(`${room.replace('Illustrated','')}-${time}`,`scene-${room}-${time}`);
    for(const theme of ['light','graphite','midnight','sepia'])readPalette(theme,theme);
    // The illustration that selects groups of equipment, with the catalog categories behind each drawing.
    const sections=[...new Set(items.map(item=>item.category))];
    const setup=app('setupCategories').map(({id,label,box,art,matches})=>({id,label,box,art,categories:sections.filter(name=>matches(name))}));
    return {items,setup,names,english:Object.fromEntries(Object.entries(names).map(([type,name])=>[type,AudioSystemLanguage.translate(name)])),
        brands:Object.fromEntries(Object.keys(names).map(type=>[type,window.EquipmentBrands?.identity?.(type)||null])),
        descriptions:plain('catalogDescriptions'),families:plain('DEVICE_FAMILIES'),furniture:plain('FURNITURE_TYPES'),interfaces:plain('INTERFACE_DEVICES'),
        amps:plain('FIXED_AMP_SPECS'),passive:{...plain('FIXED_PASSIVE_SPECS'),...plain('BOOKSHELF_SPEAKERS'),...plain('FLOOR_SPEAKERS')},active:{...plain('ACTIVE_SPEAKER_RATINGS'),...plain('ACTIVE_SUB_RATINGS')},
        headphones:plain('HEADPHONE_SPECS'),headphoneOutputs:plain('HEADPHONE_OUTPUT_SPECS'),profiles:plain('LISTENING_PROFILES'),voicings:plain('AMPLIFICATION_VOICINGS'),
        integrated:plain('INTEGRATED_AMPS'),preamps:plain('CUSTOM_PREAMPS'),powers:plain('CUSTOM_POWER_AMPS'),electrical:plain('ELECTRICAL_MODEL'),rooms:plain('ROOM_PRESETS'),
        groups:Object.fromEntries(['TURNTABLE_TYPES','SOURCE_TYPES','EQ_TYPES','BT_RX_TYPES','BT_TX_TYPES','SUB_TYPES','MIXER_TYPES','CROSSOVER_TYPES','SPEAKER_SWITCH_TYPES','PASSIVE_SUB_TYPES','MATRIX_TYPES','RCA_SWITCH_TYPES','PASSIVE_SPK','ACTIVE_SPK','HP_TYPES','BT_HP_TYPES','BT_PAIR_RECEIVERS','POWER_OUTPUT_TYPES'].map(name=>[name,set(name)])),
        world:[app('world.offsetWidth'),app('world.offsetHeight')],floor:app('ROOM_FLOOR_OVERLAP'),sideInset:app('ROOM_SIDE_INSET'),palettes};
}

(async()=>{
    fs.mkdirSync(out,{recursive:true});
    const server=await startAppServer(),browser=await chromium.launch({args:['--no-sandbox']});
    try{
        const first=await openPage(browser,server.url);
        const catalog=await first.evaluate(describeCatalog);catalog.pending=[...PENDING];
        const types=only.length?only:Object.keys(catalog.names).filter(type=>!PENDING.has(type));
        fs.writeFileSync(path.join(out,'catalog.json'),JSON.stringify(catalog));
        const queue=[...types],failures=[];
        const work=async page=>{for(let type;(type=queue.shift());){try{console.log(type,await exportType(page,type));}catch(error){failures.push(type);console.error('FAILED',type,error.message.split('\n')[0]);}}};
        const pages=[first,...await Promise.all(Array.from({length:Math.min(WORKERS,types.length)-1},()=>openPage(browser,server.url)))];
        await Promise.all(pages.map(work));
        if(failures.length)process.exitCode=1;
    }finally{await browser.close();await server.close();}
})();
