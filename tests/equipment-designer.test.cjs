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
test('layout uses the catalogue scale and limits what a front can hold',()=>{
    const design=E.normalize({base:'integrated',width:430,height:55});
    const shape=E.layout(design);
    assert.deepEqual([shape.widthPx,shape.heightPx,shape.rows],[760,97,1]);
    assert.equal(shape.fits,false,'a full integrated amplifier does not fit one 55 mm row');
    assert.match(E.validate(design)[0],/não cabem/);
    assert.equal(E.layout({...design,height:100}).rows,2);
    assert.deepEqual(E.fittingWidths(E.normalize({base:'headphone',screen:{kind:'none'},ports:['input','phones']})),[330,430]);
    const compact=E.normalize({base:'headphone',name:'H',screen:{kind:'none'},ports:['input']});
    assert(E.fittingWidths(compact).includes(215),'a pared-down headphone amplifier fits a half-width front');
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
