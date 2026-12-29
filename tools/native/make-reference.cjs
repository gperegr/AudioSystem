#!/usr/bin/env node
/* Records how the browser edition behaves so that the native tests can be compared with it.
 *
 * reference.json holds, for a few complete systems, every audio parameter after cabling, plus the verdict
 * of the connection rules for many pairs of connectors. Each <system>.f32 is the stereo output that
 * Chromium renders for that system and signal.wav is the music that both editions play.
 *
 * Usage: node tools/native/make-reference.cjs <output-dir>
 */
const fs=require('node:fs'),path=require('node:path');
const {chromium}=require('playwright');
const {startAppServer}=require('../../tests/helpers/static-server.cjs');
const {openPage}=require('./browser-lab.cjs');
const out=path.resolve(process.argv[2]||'build/native-reference'),RATE=48000,SECONDS=1.5;

// [type, settings] and [from, output, to, input].
const SYSTEMS={
    integrated:{devices:[['cdPlayer'],['integratedBlue',{volume:.6,bass:4,treble:-2,balance:.2}],['spkPassiveWood'],['spkPassiveCarbon']],cables:[[0,'outL',1,'line0L'],[0,'outR',1,'line0R'],[1,'speakerL',2,'in'],[1,'speakerR',3,'in']]},
    headphones:{devices:[['streamer'],['headphoneAmp',{volume:.9}],['headphone'],['hpOpenRing']],cables:[[0,'outL',1,'inL'],[0,'outR',1,'inR'],[1,'outPhone',2,'in'],[1,'outAux',3,'in']]},
    separates:{devices:[['streamer'],['eqStudio',{eq:[6,3,0,-4,0,2,5]}],['preReference',{volume:.7}],['powerValve'],['floorDiamond'],['floorCoax']],cables:[[0,'outL',1,'inL'],[0,'outR',1,'inR'],[1,'outL',2,'line0L'],[1,'outR',2,'line0R'],[2,'preL',3,'inL'],[2,'preR',3,'inR'],[3,'outL',4,'in'],[3,'outR',5,'in']]},
    active:{devices:[['cdPlayer'],['mixer',{channelVolumes:[1,.5,.2]}],['crossover'],['spkActiveMonitor'],['subwoofer']],cables:[[0,'outL',1,'in1L'],[0,'outR',1,'in1R'],[1,'outL',2,'inL'],[1,'outR',2,'inR'],[2,'outMidL',3,'in'],[2,'outLowR',4,'in']]},
    lowLoad:{devices:[['cdPlayer'],['integratedSilver',{volume:1}],['speakerSwitch'],['spkPassiveGridBlack'],['subwooferPassive']],cables:[[0,'outL',1,'line0L'],[0,'outR',1,'line0R'],[1,'speakerL',2,'inAmpL'],[1,'speakerR',2,'inAmpR'],[2,'outAL',3,'in'],[2,'outAR',4,'inR']]},
    protection:{devices:[['cdPlayer'],['powerStereo'],['spkPassiveGridBlack'],['speaker']],cables:[[0,'outL',1,'inL'],[0,'outR',1,'inR'],[1,'outL',2,'in'],[1,'outR',3,'in']]},
    vinyl:{devices:[['turntable',{vinylNoiseLevel:'none',tt:{pitch:0,output:'line'}}],['integratedBlue',{volume:.6}],['spkPassiveWood'],['spkPassiveCarbon']],cables:[[0,'outL',1,'line0L'],[0,'outR',1,'line0R'],[1,'speakerL',2,'in'],[1,'speakerR',3,'in']]},
    phono:{devices:[['turntable',{vinylNoiseLevel:'none',tt:{pitch:0,output:'phono'}}],['phonoConverter'],['headphoneAmp',{volume:.7}],['headphone']],cables:[[0,'outL',1,'inL'],[0,'outR',1,'inR'],[1,'outL',2,'inL'],[1,'outR',2,'inR'],[2,'outPhone',3,'in']]},
    receiver:{devices:[['cdPlayer'],['receiver',{receiverInput:'line2',volume:.6,bass:6,treble:-3,balance:.2}],['spkPassiveWood'],['spkPassiveCarbon'],['headphone']],cables:[[0,'outL',1,'line2L'],[0,'outR',1,'line2R'],[1,'spkOutL',2,'in'],[1,'spkOutR',3,'in'],[1,'outPhone',4,'in']]},
    aurenne:{devices:[['cdPlayer'],['preAurenne220',{aurenne220:{volumeStep:24,bass:4,treble:-2,loudness:true,subsonic:true}}],['powerAurenne220'],['spkPassiveWood'],['spkPassiveWood']],cables:[[0,'outL',1,'auxL'],[0,'outR',1,'auxR'],[1,'preL',2,'inL'],[1,'preR',2,'inR'],[2,'speakerAL',3,'in'],[2,'speakerAR',4,'in']]},
    stream:{devices:[['streamIntegrated',{volume:.6}],['spkPassiveWood'],['subwoofer'],['hpClassic']],cables:[[0,'speakerL',1,'in'],[0,'preR',2,'in'],[0,'outPhone',3,'in']]},
    classic:{devices:[['cdPlayer'],['benchMeter'],['preClassic',{classicMode:3,classicBassL:5,classicTrebleR:-4,classicLowCut:true}],['powerAmp',{volume:.7}],['speaker'],['spkPassiveCarbon']],cables:[[0,'outL',1,'inL'],[0,'outR',1,'inR'],[1,'outL',2,'line0L'],[1,'outR',2,'line0R'],[2,'preL',3,'inL'],[2,'preR',3,'inR'],[3,'outL',4,'in'],[3,'outR',5,'in']]},
    selected:{devices:[['streamer'],['rcaMatrix'],['preamp',{volume:.9,bass:5}],['powerStereo'],['shelfRadiator'],['shelfCoax']],cables:[[0,'outL',1,'in1L'],[0,'outR',1,'in1R'],[1,'out1L',2,'in1L'],[1,'out1R',2,'in1R'],[2,'outL',3,'inL'],[2,'outR',3,'inR'],[3,'outL',4,'in'],[3,'outR',5,'in']]},
};
const PAIRED=['cdPlayer','turntable','tapeDeck','integratedBlue','integratedCompact','powerStereo','powerBias','headphoneAmp','headphoneAmp4','spkPassiveWood','spkActiveMonitor','spkActiveCompact','subwoofer','subwooferPassive','headphone','hpOpenRing','adapterRcaP2','adapterP10P2','adapterP2Rca','rcaSwitch','rcaMatrix','speakerSwitch','phonoConverter','speakerConverter','eqStudio','preControl','crossover','btTransmitterPro','receiver','preAurenne220','powerAurenne220','streamIntegrated','preGlass','audioInterface1','signalGenerator','benchMeter'];

function writeSignal(file){
    const frames=RATE*SECONDS,data=Buffer.alloc(44+frames*4);let seed=12345,low=0;
    data.write('RIFF',0);data.writeUInt32LE(36+frames*4,4);data.write('WAVEfmt ',8);data.writeUInt32LE(16,16);data.writeUInt16LE(1,20);data.writeUInt16LE(2,22);
    data.writeUInt32LE(RATE,24);data.writeUInt32LE(RATE*4,28);data.writeUInt16LE(4,32);data.writeUInt16LE(16,34);data.write('data',36);data.writeUInt32LE(frames*4,40);
    for(let i=0;i<frames;i++){
        const t=i/RATE,fade=Math.min(1,i/2000,(frames-i)/2000);seed=(Math.imul(seed,1664525)+1013904223)>>>0;low+=.2*(seed/2147483648-1-low);
        data.writeInt16LE(Math.round(fade*(.35*Math.sin(2*Math.PI*110*t)+.2*Math.sin(2*Math.PI*987*t)+.3*low)*32767),44+i*4);
        data.writeInt16LE(Math.round(fade*(.35*Math.sin(2*Math.PI*82*t)+.2*Math.sin(2*Math.PI*3100*t)*Math.sin(5*t)+.2*low)*32767),46+i*4);
    }
    fs.writeFileSync(file,data);return data.toString('base64');
}

// Runs in the page: builds one system through the application's own functions.
function buildSystem({devices,cables}){
    window.__app(`(({devices,cables})=>{
        Object.values(appState.project.devices).forEach(dev=>deleteDevice(dev));
        window.__first=window.__audio.nodes.length;window.__built=[];
        devices.forEach(([type,settings],index)=>{
            const start=window.__audio.nodes.length,before=new Set(Object.keys(appState.project.devices));createDevice(type,1000+index*1000,300);
            const dev=Object.values(appState.project.devices).find(item=>!before.has(item.id));if(!dev)throw new Error('Could not create '+type);
            if(settings)applySavedDevice(dev,{settings:{...JSON.parse(JSON.stringify(dev.state)),...settings},powered:true});
            window.__built.push({dev,start});
        });
        cables.forEach(([from,out,to,input])=>{try{connectProjectPorts(window.__built[from].dev,out,window.__built[to].dev,input);}catch(error){throw new Error([from,out,to,input].join(' ')+': '+error.message);}});
        updateCables();updateCableFlows();
    })(${JSON.stringify({devices,cables})})`);
}
async function renderSystem({signal,seconds}){
    const log=window.__audio,records=new Map(log.nodes.map(record=>[record.id,record]));
    const context=new OfflineAudioContext(2,48000*seconds,48000),made=new Map();
    const keys={gain:'createGain',biquad:'createBiquadFilter',shaper:'createWaveShaper',analyser:'createAnalyser',compressor:'createDynamicsCompressor',convolver:'createConvolver',delay:'createDelay',panner:'createStereoPanner'};
    const native=name=>Object.getPrototypeOf(OfflineAudioContext.prototype)[name].bind(context);
    const make=id=>{
        if(made.has(id))return made.get(id);
        const {kind,node,params,b,a}=records.get(id);let copy=null;
        if(kind==='iir')copy=native('createIIRFilter')(b,a);
        else if(kind==='splitter')copy=native('createChannelSplitter')(node.numberOfOutputs);
        else if(kind==='merger')copy=native('createChannelMerger')(node.numberOfInputs);
        else if(keys[kind])copy=native(keys[kind])();
        if(copy){
            if(kind==='biquad')copy.type=node.type;
            if(kind==='shaper'){copy.curve=node.curve;copy.oversample=node.oversample;}
            if(kind==='convolver'){copy.normalize=node.normalize;copy.buffer=node.buffer;}
            for(const [key,value] of Object.entries(params))copy[key].value=value;
        }
        made.set(id,copy);return copy;
    };
    const app=window.__app('appState.audio');
    for(const [from,to,output,input] of [...log.edges]){
        const source=records.has(from)&&make(from),target=to===-1?context.destination:records.has(to)&&make(to);
        if(source&&target)source.connect(target,output,input);
    }
    const bytes=Uint8Array.from(atob(signal),char=>char.charCodeAt(0)),buffer=await context.decodeAudioData(bytes.buffer);
    const player=native('createBufferSource')(),split=native('createChannelSplitter')(2),source=window.__built[0].dev;player.buffer=buffer;player.connect(split);
    ['genL','genR'].forEach((name,index)=>{const gain=make(source.nodes[name].__id);gain.gain.value=1;split.connect(gain,index);});
    player.start();
    const result=await context.startRendering(),left=result.getChannelData(0),right=result.getChannelData(1),mixed=new Float32Array(left.length*2);
    for(let i=0;i<left.length;i++){mixed[i*2]=left[i];mixed[i*2+1]=right[i];}
    let text='';const raw=new Uint8Array(mixed.buffer);for(let i=0;i<raw.length;i+=32768)text+=String.fromCharCode(...raw.subarray(i,i+32768));
    void app;return btoa(text);
}
function describeSystem(){
    return window.__built.map(({dev,start},index)=>({type:dev.type,loads:Object.fromEntries(Object.entries(dev.channelLoads||{}).map(([key,value])=>[key,Number.isFinite(value)?value:null])),notes:(dev.powerStatusVisual?.notes||[]).map(note=>note.detail),
        params:window.__audio.nodes.slice(start,window.__built[index+1]?.start??undefined).map(node=>({...node.params}))}));
}
// Every pair of fitting connectors between two devices, with an existing upstream feed for passive equipment.
function describePairs(types){
    return window.__app(`(types=>{
        Object.values(appState.project.devices).forEach(dev=>deleteDevice(dev));
        const devices=types.map((type,index)=>{const before=new Set(Object.keys(appState.project.devices));createDevice(type,300+(index%8)*1000,(index>>3)*700);return Object.values(appState.project.devices).find(item=>!before.has(item.id));});
        const at=type=>devices[types.indexOf(type)];
        const feeds=[['cdPlayer','outL','adapterRcaP2','inL'],['headphoneAmp','outPhone','adapterP10P2','inStereo'],['integratedBlue','speakerL','speakerSwitch','inL'],['powerStereo','outL','spkPassiveWood','in']];
        const linked=feeds.map(([from,out,to,input])=>{try{connectProjectPorts(at(from),out,at(to),input);return [from,out,to,input];}catch(error){return null;}}).filter(Boolean);
        const result=[],ports=devices.flatMap((dev,index)=>[...dev.el.querySelectorAll('.port')].map(port=>({type:types[index],port})));
        for(const a of ports)for(const b of ports){
            if(a.port.dataset.io!=='out'||b.port.dataset.io!=='in'||a.type===b.type)continue;
            const plug=type=>type.startsWith('rca')?'rca':type;if(plug(a.port.dataset.type)!==plug(b.port.dataset.type))continue;
            const verdict=getPortCompatibility(a.port,b.port);
            result.push([a.type,a.port.dataset.node,b.type,b.port.dataset.node,verdict.compatible,verdict.reason,!!verdict.damageRisk]);
        }
        return {linked,pairs:result};
    })(${JSON.stringify(types)})`);
}

(async()=>{
    fs.mkdirSync(out,{recursive:true});
    const signal=writeSignal(path.join(out,'signal.wav')),server=await startAppServer(),browser=await chromium.launch(),reference={systems:{}};
    try{
        let page;
        const fresh=async()=>{await page?.close();return page=await openPage(browser,server.url);}; // Offline renders do not give their memory back.
        for(const [name,system] of Object.entries(SYSTEMS)){
            await fresh();
            await page.evaluate(buildSystem,system);
            await page.waitForTimeout(150);
            reference.systems[name]={...system,described:await page.evaluate(describeSystem)};
            fs.writeFileSync(path.join(out,name+'.f32'),Buffer.from(await page.evaluate(renderSystem,{signal,seconds:SECONDS}),'base64'));
        }
        await fresh();reference.types=PAIRED;Object.assign(reference,await page.evaluate(describePairs,PAIRED));
        fs.writeFileSync(path.join(out,'reference.json'),JSON.stringify(reference));
        console.log(`${Object.keys(SYSTEMS).length} systems and ${reference.pairs.length} connections recorded`);
    }finally{await browser.close();await server.close?.();}
    process.exit(0);
})().catch(error=>{console.error(error);process.exit(1);});
