/* Opens the browser edition with its Web Audio graph recorded and its application scope reachable.
 * Shared by the equipment exporter and the reference generator of the native app. */
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'../..'),SCALE=2;

function recordAudio(){
    // Every node gets an id; edges and the last value or target of every parameter are kept.
    const log=window.__audio={nodes:[],edges:[]},Native=window.AudioContext;
    const params=new WeakMap();
    const kinds={createGain:'gain',createBiquadFilter:'biquad',createWaveShaper:'shaper',createIIRFilter:'iir',createChannelSplitter:'splitter',createChannelMerger:'merger',createAnalyser:'analyser',createDynamicsCompressor:'compressor',createConvolver:'convolver',createDelay:'delay',createOscillator:'oscillator',createBufferSource:'buffer',createStereoPanner:'panner'};
    for(const [method,kind] of Object.entries(kinds)){
        const original=BaseAudioContext.prototype[method];
        BaseAudioContext.prototype[method]=function(...args){
            const node=original.apply(this,args),record={id:log.nodes.length,kind,node,params:{}};
            if(kind==='iir'){record.b=[...args[0]];record.a=[...args[1]];}
            for(const key of ['gain','frequency','Q','detune','threshold','knee','ratio','attack','release','delayTime','pan'])if(node[key] instanceof AudioParam){params.set(node[key],{record,key});record.params[key]=node[key].value;}
            node.__id=record.id;log.nodes.push(record);return node;
        };
    }
    const value=Object.getOwnPropertyDescriptor(AudioParam.prototype,'value');
    const note=(param,next)=>{const entry=params.get(param);if(entry)entry.record.params[entry.key]=next;};
    Object.defineProperty(AudioParam.prototype,'value',{...value,set(next){note(this,Number(next));value.set.call(this,next);}});
    for(const method of ['setTargetAtTime','setValueAtTime','linearRampToValueAtTime','exponentialRampToValueAtTime']){
        const original=AudioParam.prototype[method];
        AudioParam.prototype[method]=function(next,...args){note(this,next);return original.call(this,next,...args);};
    }
    const connect=AudioNode.prototype.connect,disconnect=AudioNode.prototype.disconnect;
    AudioNode.prototype.connect=function(to,output=0,input=0){if(to instanceof AudioNode)log.edges.push([this.__id??-1,to.__id??-1,output,input]);return connect.apply(this,arguments);};
    AudioNode.prototype.disconnect=function(to){log.edges=log.edges.filter(edge=>!(edge[0]===this.__id&&(to===undefined||edge[1]===to.__id)));return disconnect.apply(this,arguments);};
    window.AudioContext=function(options){return new Native({...options,sampleRate:48000});};
}

async function openPage(browser,url){
    const context=await browser.newContext({viewport:{width:2700,height:1700},deviceScaleFactor:SCALE,reducedMotion:'reduce'}),page=await context.newPage();
    page.setDefaultTimeout(60000);
    await page.addInitScript(recordAudio);
    await page.route('**/*',async route=>{
        const target=new URL(route.request().url());
        if(!['127.0.0.1','localhost'].includes(target.hostname))return route.abort();
        if(target.pathname!=='/script.js')return route.continue();
        const source=fs.readFileSync(path.join(root,'script.js'),'utf8').replace('bindings.set(el,control)','bindings.set(el,control);(window.__controls||=new Map()).set(el,control)');
        const marker='        renderVisuals();',index=source.lastIndexOf(marker);
        // Direct eval reaches the application's lexical scope, like the test seam does.
        return route.fulfill({contentType:'application/javascript',body:source.slice(0,index)+'window.__app=code=>eval(code);\n'+source.slice(index)});
    });
    require('../../tests/helpers/studio-entry.cjs')(page);
    await page.goto(url);
    await page.locator('#headphone-calibration-skip').click();
    await page.getByRole('button',{name:'Agora não',exact:true}).click();
    // The lettering decides where some sockets sit, so every font must be there first.
    await page.evaluate(()=>Promise.all([...document.fonts].map(font=>font.load().catch(()=>null))));
    return page;
}

module.exports={openPage,root,SCALE};
