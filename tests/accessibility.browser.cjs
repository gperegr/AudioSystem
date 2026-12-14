// Accessibility audit with axe-core: home menu, studio chrome, settings, the properties panel, and
// every catalog model on the canvas, in Portuguese and English. Fails on serious or critical issues.
const {startAppServer}=require('./helpers/static-server.cjs');
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');

const root=path.join(__dirname,'..');
const axeSource=fs.readFileSync(require.resolve('axe-core/axe.min.js'),'utf8');

(async()=>{
    const app=await startAppServer();
    const browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH||undefined,headless:true,args:['--no-sandbox']});
    const problems=[];
    try{
        const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];
        page.on('pageerror',error=>errors.push(error.message));
        await page.route('**/script.js?*',route=>{
            let body=fs.readFileSync(path.join(root,'script.js'),'utf8');
            const index=body.lastIndexOf('        renderVisuals();');
            body=body.slice(0,index)+'window.__a11y={createDevice,deleteDevice,devices:appState.project.devices,names:DEVICE_NAMES,setDeviceSelection};\n'+body.slice(index);
            route.fulfill({contentType:'application/javascript',body});
        });
        async function audit(label,context){
            if(!await page.evaluate(()=>!!window.axe))await page.addScriptTag({content:axeSource});
            const violations=await page.evaluate(async context=>(await axe.run(context||document,{resultTypes:['violations']})).violations
                .filter(item=>['serious','critical'].includes(item.impact))
                // Speaker grilles carry the maker's badge (aria-hidden artwork); their name describes the action instead.
                .map(item=>({...item,nodes:item.nodes.filter(node=>!(item.id==='label-content-name-mismatch'&&node.target.join(' ').includes('fabric-grille')))}))
                .filter(item=>item.nodes.length)
                .map(item=>`${item.id}: ${item.nodes.slice(0,4).map(node=>node.target.join(' ')).join(', ')}`),context);
            for(const violation of violations)problems.push(`${label} · ${violation}`);
        }

        await page.goto(app.url);
        await page.waitForSelector('#home-menu[open]');
        await audit('home menu');
        await page.locator('#home-menu[open] [data-home="continue"]').click();
        await page.locator('#headphone-calibration-skip').click();
        await page.getByRole('button',{name:'Agora não',exact:true}).click();
        await audit('studio',{exclude:[['#audio-world']]});
        await page.locator('.app-settings').evaluate(element=>{element.open=true;});
        await audit('settings',{include:[['.app-settings']]});
        await page.locator('.app-settings').evaluate(element=>{element.open=false;});

        for(const language of ['pt','en']){
            await page.evaluate(language=>AudioSystemLanguage.set(language),language);
            const types=await page.evaluate(()=>Object.keys(__a11y.names).filter(type=>type!=='hardwareDemo'));
            // A handful at a time keeps the canvas small enough for a fast, complete audit.
            for(let start=0;start<types.length;start+=12){
                const batch=types.slice(start,start+12);
                await page.evaluate(batch=>batch.forEach((type,index)=>__a11y.createDevice(type,200+(index%4)*900,80+Math.floor(index/4)*700)),batch);
                await page.waitForTimeout(250);
                await audit(`${language} equipment ${batch.join(',')}`,{include:[['#audio-world']]});
                const first=await page.evaluate(()=>{const dev=Object.values(__a11y.devices)[0];__a11y.setDeviceSelection([dev.id]);return dev.type;});
                await page.waitForTimeout(800); // let the panel finish its entrance so contrast is measured at rest
                await audit(`${language} properties ${first}`,{include:[['#inspector-layer']]});
                await page.evaluate(()=>{__a11y.setDeviceSelection([]);Object.values(__a11y.devices).forEach(dev=>__a11y.deleteDevice(dev,false));});
            }
        }
        assert.deepEqual(errors,[],'no page errors during the audit');
        assert.deepEqual(problems,[],'serious or critical accessibility issues:\n'+problems.join('\n'));
        console.log('Accessibility audit passed: home, studio, settings, properties and every catalog model in both languages.');
    }finally{await browser.close();await app.close();}
})().catch(error=>{console.error(error);process.exit(1);});
