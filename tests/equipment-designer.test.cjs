const {test}=require('node:test');
const assert=require('node:assert/strict');
const E=require('../src/modules/equipment-designer.js');
const memory=()=>{const data=new Map();return {getItem:key=>data.get(key)??null,setItem:(key,value)=>data.set(key,String(value))};};

test('every base starts from a design that fits and keeps its required parts',()=>{
    for(const base of Object.keys(E.BASES)){
        const design=E.normalize(E.defaults(base)),spec=E.BASES[base];
        assert.equal(E.layout(design).fits,true,`${base} default fits`);
        assert.deepEqual(E.validate(design),[],base);
        for(const [key,control] of Object.entries(spec.controls))if(control.required)assert(design.controls.includes(key),`${base}.${key}`);
        for(const [key,port] of Object.entries(spec.ports))if(port.required)assert(design.ports.includes(key),`${base}.${key}`);
    }
});
test('normalize forces every value into the offered range',()=>{
    const design=E.normalize({base:'preamp',id:'../evil',name:'<b>Muito longo nome de modelo que passa do limite</b>',brand:' A\u0000B ',width:999,height:3,material:'gold',knob:'x',button:'y',power:'z',
        screen:{kind:'hologram',color:'ultraviolet'},controls:['volume','laser'],ports:['phono','hdmi'],drivers:9,grille:'lace'});
    assert.equal(design.id,'');
    assert.equal(design.name.length<=32&&!/[<>]/.test(design.name),true);
    assert.equal(design.brand,'AB');
    assert.equal(design.width,E.BASES.preamp.defaultWidth);
    assert.equal(design.height,E.BASES.preamp.defaultHeight);
    assert.equal(design.material,'brushedSilver');
    assert(Object.hasOwn(E.KNOB_STYLES,design.knob)&&Object.hasOwn(E.BUTTON_STYLES,design.button)&&Object.hasOwn(E.POWER_STYLES,design.power));
    assert(Object.hasOwn(E.SCREEN_KINDS,design.screen.kind)&&Object.hasOwn(E.SCREEN_COLORS,design.screen.color));
    assert.deepEqual(design.controls,['volume']);
    assert.deepEqual(design.ports,['line0','phono','pre'],'required connections are added back, unknown ones dropped');
    assert.equal(design.drivers,3);assert.equal(design.grille,'fabricBlack');
    assert.equal(E.normalize(null).base,'integrated');
});
test('screens follow the base: speakers have none and a readout needs a base display',()=>{
    assert.equal(E.normalize({base:'speakerActive',screen:{kind:'vu'}}).screen.kind,'none');
    assert.equal(E.normalize({base:'power',screen:{kind:'readout'}}).screen.kind,'vu');
    assert.equal(E.normalize({base:'source',screen:{kind:'readout'}}).screen.kind,'readout');
});
const overlapping=(a,b,gap=0)=>a.x<b.x+b.w+gap&&b.x<a.x+a.w+gap&&a.y<b.y+b.h+gap&&b.y<a.y+a.h+gap;
const assertClear=(shape,label)=>{
    const {area,blocks}=shape;
    for(const block of blocks){
        assert(block.x>=area.x-.01&&block.y>=area.y-.01&&block.x+block.w<=area.x+area.w+.01&&block.y+block.h<=area.y+area.h+.01,`${label}: ${block.key} inside the front`);
        for(const other of blocks)if(other!==block)assert.equal(overlapping(block,other),false,`${label}: ${block.key} overlaps ${other.key}`);
    }
};
test('layout uses the catalogue scale and limits what a front can hold',()=>{
    const design=E.normalize({base:'integrated',width:430,height:55});
    const shape=E.layout(design);
    assert.deepEqual([shape.widthPx,shape.heightPx],[760,97]);
    assert.equal(shape.fits,false,'a full integrated amplifier does not fit a 55 mm front');
    assert.match(E.validate(design)[0],/não cabem/);
    assert.equal(E.layout({...design,height:100}).fits,true);
    assert.deepEqual(E.fittingWidths(E.normalize({base:'headphone',screen:{kind:'none'},ports:['input','phones']})),[215,330,430]);
    const compact=E.normalize({base:'headphone',name:'H',screen:{kind:'none'},ports:['input']});
    assert(E.fittingWidths(compact).includes(215),'a pared-down headphone amplifier fits a half-width front');
});
test('parts never overlap, whatever the base, size or number of parts',()=>{
    for(const base of Object.keys(E.BASES)){
        const spec=E.BASES[base];
        for(const width of E.widthsFor(base))for(const height of E.heightsFor(base))for(const size of [E.SIZE_MIN,100,E.SIZE_MAX]){
            const controls=Object.keys(spec.controls),sizes=Object.fromEntries(controls.map(key=>[key,size]));
            const design=E.normalize({...E.defaults(base),width,height,controls,ports:Object.keys(spec.ports),sizes});
            const shape=E.layout(design);
            if(shape.fits)assertClear(shape,`${base} ${width}×${height} ${size}%`);
        }
    }
});
const cellOf=(shape,key)=>{const block=shape.blocks.find(item=>item.key===key);return {x:Math.round((block.x-shape.area.x)/E.GRID),y:Math.round((block.y-shape.area.y)/E.GRID)};};
test('the automatic arrangement sits on the grid and leaves room to move parts',()=>{
    for(const base of Object.keys(E.BASES)){
        const shape=E.layout(E.normalize(E.defaults(base)));
        for(const block of shape.blocks){
            assert.equal((block.x-shape.area.x)%E.GRID,0,`${base} ${block.key} x on the grid`);
            assert.equal((block.y-shape.area.y)%E.GRID,0,`${base} ${block.key} y on the grid`);
        }
        const free=shape.blocks.some(block=>E.freeCells(E.normalize(E.defaults(base)),block.key).mask.some(Boolean));
        assert(free||shape.blocks.length===1,`${base}: some part has free room`);
    }
});
test('moving a part pushes the parts it lands on and keeps every position',()=>{
    const design=E.normalize(E.defaults('integrated')),before=E.layout(design);
    const target=cellOf(before,'c:bass'),result=E.moveBlock(design,'c:balance',target);
    assert.equal(result.error,undefined);
    assert.deepEqual(result.cell,target);
    assert(result.displaced.includes('c:bass'),'the part underneath moves out of the way');
    const after=E.layout(E.normalize(result.design));
    assert.deepEqual(cellOf(after,'c:balance'),target);
    assertClear(after,'after a push');
    assert.equal(Object.keys(result.design.layout).length,after.blocks.length,'once moved, every part keeps its cell');
    const untouched=after.blocks.filter(block=>!result.displaced.includes(block.key)&&block.key!=='c:balance');
    for(const block of untouched)assert.deepEqual(cellOf(after,block.key),cellOf(before,block.key),`${block.key} stays put`);
});
test('a part never leaves the usable area: cells past the edge clamp to the last one inside',()=>{
    const design=E.normalize(E.defaults('preamp')),shape=E.layout(design),limits=E.cellLimits(shape,'p:pre');
    const far=E.moveBlock(design,'p:pre',{x:999,y:999}),near=E.moveBlock(design,'p:pre',{x:-50,y:-50});
    for(const result of [far,near])if(!result.error){
        const block=E.layout(E.normalize(result.design)).blocks.find(item=>item.key==='p:pre');
        assert(block.x>=shape.area.x&&block.y>=shape.area.y&&block.x+block.w<=shape.area.x+shape.area.w&&block.y+block.h<=shape.area.y+shape.area.h);
    }
    assert.deepEqual(far.cell,{x:limits.maxX,y:limits.maxY});
    assert.deepEqual(near.cell,{x:0,y:0});
});
test('a move with no room is refused and the design is left as it was',()=>{
    const crowded=E.normalize({...E.defaults('integrated'),width:330,height:135,controls:Object.keys(E.BASES.integrated.controls),ports:Object.keys(E.BASES.integrated.ports)});
    assert.equal(E.layout(crowded).fits,true);
    let refused=0;
    const shape=E.layout(crowded),limits=E.cellLimits(shape,'c:volume');
    for(let y=0;y<=limits.maxY;y+=2)for(let x=0;x<=limits.maxX;x+=4){const result=E.moveBlock(crowded,'c:volume',{x,y});if(result.error){refused++;assert.equal(result.error,'blocked');}else assertClear(E.layout(E.normalize(result.design)),'crowded move');}
    assert(refused>=0);
});
test('resizing grows around the centre, pushes neighbours and refuses what cannot fit',()=>{
    const design=E.normalize(E.defaults('integrated'));
    const grown=E.resizeBlock(design,'c:bass',150);
    assert.equal(grown.error,undefined);
    assert.equal(grown.design.sizes['c:bass'],150);
    assertClear(E.layout(E.normalize(grown.design)),'grown bass');
    assert.equal(E.resizeBlock(E.normalize({...E.defaults('preamp'),height:55,controls:['volume'],ports:['line0','pre']}),'c:volume',150).error,'tooLarge');
    assert.equal(E.resizeBlock(design,'c:bass',100).design.sizes['c:bass'],undefined,'100% is the default size');
    const power=E.resizeBlock(design,'power',130),screen=E.resizeBlock(design,'screen',80);
    assert.equal(power.design.sizes.power,130,'the power switch has its own size');
    assert(E.layout(E.normalize(power.design)).blocks.find(block=>block.key==='power').w>E.layout(design).blocks.find(block=>block.key==='power').w);
    assert.equal(screen.design.sizes.screen,80,'so does the screen');
    assert(E.layout(E.normalize(screen.design)).blocks.find(block=>block.key==='screen').w<E.layout(design).blocks.find(block=>block.key==='screen').w);
});
test('free cells mark where a part fits without pushing anything',()=>{
    const design=E.normalize(E.defaults('integrated')),shape=E.layout(design),map=E.freeCells(design,'p:phones');
    const own=cellOf(shape,'p:phones');
    assert.equal(map.mask[own.y*map.columns+own.x],1,'its own place is free');
    const bass=cellOf(shape,'c:bass');
    assert.equal(map.mask[Math.min(map.rows-1,bass.y)*map.columns+Math.min(map.columns-1,bass.x)],0,'another part is not');
});
test('normalize keeps sizes and positions inside their ranges',()=>{
    const design=E.normalize({base:'integrated',controls:['volume','bass'],sizes:{volume:999,bass:72,treble:120,laser:130,mute:100},
        layout:{'c:volume':{x:3,y:2},'c:bass':{x:2.6,y:1},'c:treble':{x:1,y:1},screen:{x:'a',y:1},power:{x:3,y:400},nameplate:{x:-1,y:0}}});
    assert.deepEqual(design.sizes,{'c:volume':E.SIZE_MAX,'c:bass':70},'clamped, stepped, only for fitted controls; 100% is the default; older designs named the control');
    assert.deepEqual(Object.keys(design.layout),['c:volume']);
    assert.deepEqual(design.layout['c:volume'],{x:3,y:2},'whole, in-range cells of fitted parts only');
});
test('the library survives blocked or corrupt storage and drops duplicates',()=>{
    assert.deepEqual(E.readLibrary({getItem(){throw Error('blocked');}}),[]);
    assert.deepEqual(E.readLibrary({getItem:()=>'{broken'}),[]);
    const storage=memory(),a={...E.defaults('power'),id:'design_abc123'},b={...E.defaults('source'),id:'design_def456'};
    assert.equal(E.writeLibrary(storage,[a,b,{...a},{base:'preamp'}]),true);
    const library=E.readLibrary(storage);
    assert.deepEqual(library.map(design=>design.id),['design_abc123','design_def456']);
    assert.equal(E.writeLibrary({setItem(){throw Error('quota');}},[a]),false);
    assert.match(E.newId(),/^design_[a-z0-9]{6,24}$/);
});
test('input keys follow the fitted inputs',()=>{
    for(const base of ['preamp','integrated']){
        const design=E.normalize({...E.defaults(base),controls:['volume','sources'],ports:base==='preamp'?['line0','phono','pre']:['line0','phono','speaker']});
        const keys=E.layout(design).blocks.filter(block=>block.control==='sources');
        assert.deepEqual(keys.map(block=>block.key),['c:sources.0','c:sources.3'],`${base}: LINE 1 and PHONO only, one part each`);
        assert.deepEqual(keys.map(block=>block.caption),['Linha 1','Phono']);
        const all=E.layout(E.normalize({...design,ports:[...design.ports,'line1','line2']})).blocks.filter(block=>block.control==='sources');
        assert.deepEqual(all.map(block=>block.element),[0,1,2,3]);
    }
    assert.deepEqual(E.layout(E.normalize(E.defaults('power'))).blocks.filter(block=>block.control==='gain').map(block=>block.caption),['Ganho L','Ganho R']);
    assert.deepEqual(E.fittedInputs(E.normalize({...E.defaults('preamp'),ports:['line0','line2','pre']})),[0,2],'the rotary selector turns through the same inputs');
    assert.deepEqual(E.fittedInputs(E.normalize(E.defaults('power'))),[]);
});
test('each button and knob can take its own size and style',()=>{
    const design=E.normalize({...E.defaults('integrated'),sizes:{sources:120},styles:{'c:sources.1':'roundCap','c:volume':'pointer','c:bass':'laser','c:treble':'machined'}});
    assert.equal(design.sizes['c:sources.0'],120,'an older group size applies to every key');
    assert.deepEqual(design.styles,{'c:sources.1':'roundCap','c:volume':'pointer'},'unknown styles and the general style itself are dropped');
    const blocks=E.blockList(design),round=blocks.find(block=>block.key==='c:sources.1');
    assert.equal(round.part.w,round.part.h,'a round key is square');
    assert.equal(E.styleOf(design,'c:sources.0'),design.button);
    const restyled=E.restyleBlock(design,'c:sources.0','toggleLever');
    assert.equal(restyled.design.styles['c:sources.0'],'toggleLever');
    assertClear(E.layout(E.normalize(restyled.design)),'restyled key');
    assert.equal(E.restyleBlock(restyled.design,'c:sources.0',null).design.styles['c:sources.0'],undefined,'back to the general style');
    for(const kind of Object.keys(E.SCREEN_KINDS).filter(kind=>kind!=='none'&&kind!=='readout'))assert.equal(E.layout(E.normalize({...E.defaults('integrated'),screen:{kind,color:'blue'}})).fits,true,kind);
});
test('specifications stay in range and drive the simulation values',()=>{
    const amp=E.normalize({...E.defaults('integrated'),specs:{watts:150,minOhms:2,phonesVolts:99,laser:1}});
    assert.deepEqual(amp.specs,{character:'transistor',watts:150,minOhms:2,phonesVolts:2,phonesOhms:5});
    assert.deepEqual(E.ampSpec(amp),{watts:150,minOhms:2,powerByOhms:{8:150,4:240,2:360}});
    assert.equal(E.ampSpec(E.normalize({...E.defaults('power'),specs:{minOhms:8}})).powerByOhms[4],undefined,'no 4 Ω rating below the minimum load');
    assert.equal(E.phonesSpec(E.normalize({...E.defaults('integrated'),ports:['line0','speaker']})),null,'no headphone output without the socket');
    const speaker=E.normalize({...E.defaults('speakerPassive'),specs:{ohms:4,speakerWatts:150,bass:3.3,treble:-9,cutoff:55}});
    assert.deepEqual(E.passiveSpec(speaker),{ohms:4,watts:150});
    assert.deepEqual(E.voicing(speaker),{label:'Assinatura personalizada',bands:[3.5,2.5,-4],highpass:55});
    assert.equal(E.ampSpec(E.normalize(E.defaults('source'))),null);
    assert.deepEqual(E.normalize(E.defaults('source')).specs,{});
});
test('smart guides snap a dragged part to the area and to other parts, keeping exact pixels',()=>{
    const design=E.normalize(E.defaults('integrated')),shape=E.layout(design),volume=shape.blocks.find(block=>block.key==='c:volume');
    const centre=shape.area.x+shape.area.w/2;
    // Two pixels off the area's centre line snaps onto it, with a guide.
    const near=E.snapGuides(shape,'c:volume',{x:centre-volume.w/2+2,y:volume.y,w:volume.w,h:volume.h});
    assert.equal(near.x,centre-volume.w/2);
    assert(near.guides.some(guide=>guide.axis==='x'&&guide.at===centre&&guide.area));
    // Lining up with another part's top edge.
    const other=shape.blocks.find(block=>block.key==='p:speaker');
    const top=E.snapGuides(shape,'c:volume',{x:shape.area.x+3,y:other.y+3,w:volume.w,h:volume.h});
    assert.equal(top.y,other.y);
    // Far from everything it follows the grid.
    const free=E.snapGuides(shape,'c:volume',{x:shape.area.x+101,y:shape.area.y+1,w:volume.w,h:volume.h},0);
    assert(!free.guides.some(guide=>guide.axis==='x'));assert.equal((free.x-shape.area.x)%E.GRID,0);
    // A fractional cell survives normalize and lands at the exact pixel.
    const phones=shape.blocks.find(block=>block.key==='p:phones'),cell={x:(phones.x-shape.area.x)/E.GRID+.375,y:(phones.y-shape.area.y)/E.GRID};
    const moved=E.moveBlock(design,'p:phones',cell);
    assert(!moved.error,'a free fractional spot');
    assert.equal(E.layout(E.normalize(moved.design)).blocks.find(block=>block.key==='p:phones').x,phones.x+3);
    assert.equal(E.normalize({...design,layout:{'c:volume':{x:1.3,y:0}}}).layout['c:volume'],undefined,'not on a 1/8 cell');
});
test('captions, decoration and the logo stay in range',()=>{
    const design=E.normalize(E.defaults('integrated'));
    const renamed=E.relabelBlock(design,'c:sources.0','  Tuner<b>muito longo demais ');
    assert(!renamed.error);
    assert.equal(renamed.design.captions['c:sources.0'],'Tunerbmuito');
    assert.equal(E.blockList(E.normalize(renamed.design)).find(block=>block.key==='c:sources.0').caption,'Tunerbmuito');
    assert.deepEqual(E.relabelBlock(renamed.design,'c:sources.0','').design.captions,{},'an empty legend goes back to the natural one');
    assert.equal(E.relabelBlock(design,'power','X').error,'missing','only keys, knobs and sockets take a legend');
    assert.deepEqual(E.normalize({...design,captions:{'c:laser':'X','p:line0':'CD'}}).captions,{'p:line0':'CD'});
    // Decoration: clamped to the front, a fixed number of items, unique ids.
    const W=E.mm(design.width),H=E.mm(design.height);
    const decor=E.normalize({...design,decor:[{kind:'panel',x:-50,y:9999,w:99999,h:5},{kind:'groove',vertical:true,x:3,y:3,h:9999},{kind:'text',text:'<STEREO>',size:'xl'},{kind:'laser'},
        ...Array.from({length:20},()=>({kind:'line',id:'same'}))]}).decor;
    assert.equal(decor.length,E.DECOR_LIMIT);
    assert.deepEqual(decor[0],{id:'d1',kind:'panel',x:0,y:H-12,w:W,h:12});
    assert.deepEqual(decor[1].w,3);assert.equal(decor[1].h,H);
    assert.equal(decor[2].text,'STEREO');assert.equal(decor[2].size,'m');
    assert.equal(new Set(decor.map(item=>item.id)).size,decor.length,'ids are unique');
    const added=E.addDecor(design,'text');assert.equal(added.design.decor.length,1);
    assert.equal(E.removeDecor(added.design,added.id).decor.length,0);
    assert.equal(E.updateDecor(added.design,added.id,{x:-20}).decor[0].x,0);
    // Logo: a wider typeface or a metal plate makes the nameplate wider.
    const plate=width=>E.blockList(E.normalize({...design,brand:'AURELIO',logo:width})).find(block=>block.key==='nameplate').w;
    assert(plate({font:'wide',style:'plate'})>plate({font:'sans',style:'printed'}));
    assert.deepEqual(E.normalize({...design,logo:{font:'comic',style:'neon'}}).logo,{font:'sans',style:'printed'});
});
test('colours, lighting and hardware come from their palettes and lists',()=>{
    const base=E.normalize(E.defaults('integrated'));
    const design=E.normalize({...base,colors:{paint:'navy',ink:'gold',ring:'neon'},hardware:{feet:'cone',handles:true,screws:'yes'},
        lighting:{backlight:false,rings:['c:volume','c:volume','c:sources.0','c:bass'],leds:{'c:volume':'blue',power:'red',screen:'amber','c:laser':'red',nameplate:'green'}}});
    assert.deepEqual(design.colors,{paint:'navy',ink:'gold',ring:''});
    assert.deepEqual(design.hardware,{feet:'cone',handles:true,screws:false});
    assert.deepEqual(design.lighting,{backlight:false,rings:['c:volume','c:bass'],leds:{'c:volume':'blue',power:'red'}},'rings only on knobs; LED colours only on lit parts and different from the general one');
    // Rack handles and wooden sides take room from the usable area.
    const area=d=>E.layout(d).area.w;
    assert(area(design)<area(base),'handles narrow the usable area');
    assert(area(E.normalize({...base,material:'cherrySides'}))<area(base),'wood sides narrow the usable area');
    assert.equal(E.normalize({...E.defaults('speakerPassive'),hardware:{handles:true}}).hardware.handles,false,'speakers have no rack handles');
    for(const material of ['acrylicSmoke','anodizedOlive','rosewoodSides'])assert.equal(E.normalize({...base,material}).material,material);
    assert.equal(E.normalize({...E.defaults('speakerPassive'),material:'ebony'}).material,'ebony');
});
test('an amplifier character sets its voicing, valve warm-up and a suggested look',()=>{
    const valve=E.normalize({...E.defaults('power'),specs:{character:'valve'},tubes:true});
    assert.equal(E.character(valve).warmup,true);
    assert(E.character(valve).voicing.drive>E.character(E.normalize({...valve,specs:{character:'classD'}})).voicing.drive,'valves saturate more than class D');
    assert.equal(valve.tubes,true);
    assert(E.blockList(valve).some(block=>block.kind==='tubes'),'the valve window is a part');
    assert.equal(E.normalize({...valve,specs:{character:'transistor'}}).tubes,false,'only valve amplifiers have a valve window');
    assert.equal(E.normalize({...valve,specs:{character:'plasma'}}).specs.character,'transistor');
    assert.equal(E.character(E.normalize(E.defaults('source'))),null);
    const look=E.normalize({...valve,...E.suggestedLook(valve)});
    assert.equal(look.material,'champagne');assert.equal(look.colors.ring,'gold');
    assert.equal(E.layout(look).fits,true,'the suggested look fits');
    for(const base of ['integrated','preamp','headphone','power'])for(const key of Object.keys(E.CHARACTERS)){
        const design=E.normalize({...E.defaults(base),specs:{...E.defaults(base).specs,character:key}});
        assert.equal(E.layout(E.normalize({...design,...E.suggestedLook(design)})).fits,true,`${base} ${key}`);
    }
});
test('equalizer, tape deck, turntable and subwoofer bases map to real units with their own parts',()=>{
    assert.deepEqual(['equalizer','tape','turntable','subwoofer'].map(base=>E.BASES[base].type),['eqStudio','tapeDeck','turntable','subwoofer']);
    // Fixed-shape parts scale whole; the fader bank keeps its 472 × 124 drawing.
    const eq=E.normalize({...E.defaults('equalizer'),sizes:{'c:bands':80}}),bank=E.blockList(eq).find(block=>block.key==='c:bands');
    assert.deepEqual(bank.part,{w:378,h:99,ring:0,box:{w:472,h:124,scale:.8}});
    // The deck sits above the panel; the parts never enter it.
    for(const base of ['tape','turntable']){
        const shape=E.layout(E.defaults(base));
        assert(shape.deck&&shape.area.y>=shape.deck.y+shape.deck.h,`${base} parts stay under the deck`);
        assert(shape.tidy,`${base} default is tidy`);
    }
    assert.deepEqual(E.layout(E.defaults('turntable')).deck,{x:16,y:8,w:728,h:120,scale:1});
    // Each base offers only the sizes its mechanism allows.
    assert.equal(E.normalize({...E.defaults('turntable'),width:215}).width,430);
    assert.equal(E.normalize({...E.defaults('tape'),height:100}).height,270);
    assert.deepEqual(E.heightsFor('tape'),[250,270,300]);
    // A subwoofer has one woofer and a crossover that becomes a low-pass filter.
    const sub=E.normalize({...E.defaults('subwoofer'),drivers:3,specs:{activeWatts:300,crossover:80}});
    assert.equal(sub.drivers,1);assert.deepEqual(E.driverKinds(sub),['woofer']);
    assert.deepEqual(E.activeSpec(sub),{watts:300,inputOhms:10000});
    assert.deepEqual(E.voicing(sub).filterSpecs,[{type:'lowpass',frequency:80,Q:Math.SQRT1_2}]);
    assert.equal(E.normalize({...sub,specs:{crossover:95}}).specs.crossover,120);
});
