#!/usr/bin/env node
// Runs every test file of one kind in its own Node process and reports a summary.
//   node tools/run-tests.cjs unit       tests/*.test.cjs
//   node tools/run-tests.cjs browser    tests/*.browser.cjs (Playwright + Chromium)
// Extra arguments filter by file name: node tools/run-tests.cjs browser turntable
const {spawnSync}=require('node:child_process');
const fs=require('node:fs'),path=require('node:path');

const kind=process.argv[2];
const suffix={unit:'.test.cjs',browser:'.browser.cjs'}[kind];
if(!suffix){console.error('usage: run-tests.cjs unit|browser [filter...]');process.exit(2);}
const filters=process.argv.slice(3);
const dir=path.join(__dirname,'..','tests');
const files=fs.readdirSync(dir).filter(name=>name.endsWith(suffix)&&(!filters.length||filters.some(filter=>name.includes(filter)))).sort();
// Performance budgets depend on the machine; CI runs them as their own step.
const skipped=kind==='browser'&&!filters.length&&!process.env.INCLUDE_PERF?['performance.browser.cjs']:[];

const failures=[];
const started=Date.now();
for(const name of files){
    if(skipped.includes(name)){console.log(`- ${name} (skipped; run npm run test:perf)`);continue;}
    const t0=Date.now();
    const result=spawnSync(process.execPath,[path.join(dir,name)],{encoding:'utf8',timeout:Number(process.env.TEST_TIMEOUT_MS||600000),maxBuffer:64*1024*1024});
    const seconds=((Date.now()-t0)/1000).toFixed(1);
    if(result.status===0){console.log(`✓ ${name} (${seconds}s)`);continue;}
    failures.push(name);
    console.log(`✗ ${name} (${seconds}s)${result.signal?` killed by ${result.signal}`:''}`);
    const output=`${result.stdout||''}${result.stderr||''}`.trim().split('\n').slice(-40).join('\n');
    if(output)console.log(output.replace(/^/gm,'    '));
}
console.log(`\n${files.length-failures.length-skipped.filter(name=>files.includes(name)).length} passed, ${failures.length} failed in ${((Date.now()-started)/1000).toFixed(0)}s`);
process.exit(failures.length?1:0);
