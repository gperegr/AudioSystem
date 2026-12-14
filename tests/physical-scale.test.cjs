const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const PhysicalScale=require('../src/modules/physical-scale.js');
const inventory=require('./fixtures/equipment-contract-types.json');

test('the standard chassis sets the scale',()=>{
    assert.equal(PhysicalScale.px(430),760);
    assert.equal(PhysicalScale.mm(760),430);
    assert(Math.abs(PhysicalScale.PX_PER_MM-1.767)<.001);
});

test('records are drawn at their real diameter',()=>{
    const css=fs.readFileSync(path.join(__dirname,'..','styles','app.css'),'utf8');
    const size=Number(css.match(/--spotify-vinyl-size:(\d+)px/)[1]);
    assert.equal(size,PhysicalScale.RECORDS.lp.px,'canvas LP size follows the 302 mm record');
    assert.equal(PhysicalScale.RECORDS.single.px,309);
});

test('every catalog model has a physical front face',()=>{
    const missing=inventory.types.filter(type=>type!=='hardwareDemo'&&!PhysicalScale.FACES[type]);
    assert.deepEqual(missing,[]);
    for(const [type,face] of Object.entries(PhysicalScale.FACES)){
        assert(inventory.types.includes(type),`${type} is not in the inventory`);
        assert(face.width>0&&face.height>0,`${type} needs positive dimensions`);
    }
});

test('full-width components share the 430 mm chassis',()=>{
    for(const type of ['cdPlayer','integratedCompact','receiver','turntable','turntableLinear','eqStudio','preAurenne220'])assert.equal(PhysicalScale.FACES[type].width,430,type);
});
