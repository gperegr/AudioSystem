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
test('parts can be pinned to grid cells, and a pin that collides is ignored',()=>{
    const design=E.normalize(E.defaults('integrated'));
    const auto=E.layout(design),volume=auto.blocks.find(block=>block.key==='c:volume');
    assert.equal(auto.grid,E.GRID);
    assert.equal(E.canPlace(design,'c:volume',{x:0,y:0}),false,'the power switch already sits at the first cell');
    const screen=auto.blocks.find(block=>block.key==='screen');
    const onScreen={x:Math.round((screen.x-auto.area.x)/auto.grid),y:Math.round((screen.y-auto.area.y)/auto.grid)};
    assert.equal(E.canPlace(design,'c:volume',onScreen),false,'dropping on another part is refused');
    assert.equal(E.canPlace(design,'c:volume',{x:500,y:0}),false,'a cell outside the front is refused');
    let free=null;
    for(let y=0;y<30&&!free;y++)for(let x=0;x<100&&!free;x++)if((x||y)&&E.canPlace(design,'c:volume',{x,y}))free={x,y};
    assert(free,'some free cell exists');
    const pinned=E.normalize({...design,layout:{'c:volume':free}});
    const shape=E.layout(pinned),moved=shape.blocks.find(block=>block.key==='c:volume');
    assert.deepEqual([moved.x,moved.y],[shape.area.x+free.x*E.GRID,shape.area.y+free.y*E.GRID]);
    assert.equal(shape.fits,true);assertClear(shape,'pinned volume');
    const clash=E.layout(E.normalize({...design,layout:{'c:volume':onScreen}}));
    assert.notDeepEqual([clash.blocks.find(block=>block.key==='c:volume').x],[screen.x],'a colliding pin falls back to a free spot');
    assertClear(clash,'colliding pin');
    assert(volume.sizable&&!auto.blocks.find(block=>block.key==='screen').sizable);
});
test('normalize keeps sizes and positions inside their ranges',()=>{
    const design=E.normalize({base:'integrated',controls:['volume','bass'],sizes:{volume:999,bass:72,treble:120,laser:130,mute:100},
        layout:{'c:volume':{x:3,y:2},'c:bass':{x:2.6,y:1},'c:treble':{x:1,y:1},screen:{x:'a',y:1},power:{x:3,y:400},nameplate:{x:-1,y:0}}});
    assert.deepEqual(design.sizes,{volume:E.SIZE_MAX,bass:70},'clamped, stepped, only for fitted controls; 100% is the default');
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
        const keys=E.layout(design).blocks.find(block=>block.key==='c:sources');
        assert.deepEqual(keys.elements,[0,3],`${base}: LINE 1 and PHONO only`);
        const all=E.layout(E.normalize({...design,ports:[...design.ports,'line1','line2']})).blocks.find(block=>block.key==='c:sources');
        assert.deepEqual(all.elements,[0,1,2,3]);assert(all.w>keys.w,'fewer keys take less room');
    }
    assert.deepEqual(E.layout(E.normalize(E.defaults('power'))).blocks.find(block=>block.key==='c:gain').elements,[0,1]);
});
