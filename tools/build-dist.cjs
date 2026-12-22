#!/usr/bin/env node
// Production build: copies the static app to dist/, minifies every stylesheet and script that
// index.html loads, and renames them with a content hash (app.3f9c1a2b.css) so browsers can cache
// them for a long time and still pick up each release. The manual ?v= query strings in index.html
// only matter when the repository itself is served; dist/ does not need them.
//   node tools/build-script.cjs && node tools/build-dist.cjs
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const esbuild=require('esbuild');

const root=path.join(__dirname,'..');
const out=path.join(root,'dist');
// Everything the page can request at run time. Tests, tools and docs stay out of the build.
// The brand-identity fonts are only inputs to tools/build-brand-lettering.py; logos ship as SVG paths.
const publish=['index.html','manifest.webmanifest','service-worker.js','script.js','assets','src','styles','standalone'];

fs.rmSync(out,{recursive:true,force:true});
for(const entry of publish){
    const from=path.join(root,entry);
    if(fs.existsSync(from))fs.cpSync(from,path.join(out,entry),{recursive:true,filter:source=>path.basename(source)!=='.DS_Store'&&!source.endsWith('.md')&&!source.includes(path.join('fonts','brand-identities'))});
}

// Browsers resolve a relative url() held in a custom property from the stylesheet that uses the variable, not from the
// one that declares it. styles/app.css would then ask for ../../assets, which is outside the project on a site served
// from a subpath (GitHub Pages). Write the texture's own path, relative to each stylesheet, in place of the variable.
const textures=new Map();
for(const file of fs.readdirSync(path.join(root,'styles'),{recursive:true}).filter(name=>name.endsWith('.css'))){
    const sheet=path.join('styles',file);
    for(const [,name,url] of fs.readFileSync(path.join(root,sheet),'utf8').matchAll(/(--[\w-]+)\s*:\s*url\(['"]?(\.[^'")]+)['"]?\)\s*[;}]/g)){
        if(textures.has(name))throw new Error(`${name} is declared more than once: its url() cannot be written in place`);
        textures.set(name,path.join(path.dirname(sheet),url));
    }
}
const placeTextures=(css,relative)=>css.replace(/var\((--[\w-]+)\)/g,(use,name)=>textures.has(name)?`url('${path.relative(path.dirname(relative),textures.get(name)).split(path.sep).join('/')}')`:use);

const hashed=new Map();
function minifyAsset(reference){
    const relative=reference.replace(/^\.\//,'').replace(/[?#].*$/,'');
    if(hashed.has(relative))return hashed.get(relative);
    const source=path.join(root,relative);
    if(!fs.existsSync(source))throw new Error(`index.html references a missing file: ${relative}`);
    const extension=path.extname(relative);
    const loader={'.js':'js','.css':'css'}[extension];
    if(!loader)throw new Error(`unexpected asset type: ${relative}`);
    // Classic scripts share one global scope: transform (not bundle) keeps top-level names intact.
    const text=fs.readFileSync(source,'utf8');
    const {code}=esbuild.transformSync(extension==='.css'?placeTextures(text,relative):text,{loader,minify:true,legalComments:'none',charset:'utf8',sourcefile:relative});
    const hash=crypto.createHash('sha256').update(code).digest('hex').slice(0,10);
    const name=relative.slice(0,-extension.length)+'.'+hash+extension;
    fs.writeFileSync(path.join(out,name),code);
    const sizes={before:fs.statSync(source).size,after:Buffer.byteLength(code)};
    hashed.set(relative,{name,...sizes});
    return hashed.get(relative);
}

let html=fs.readFileSync(path.join(root,'index.html'),'utf8');
html=html.replace(/(<script\b[^>]*\bsrc=")(\.\/[^"]+)(")/g,(_,open,reference,close)=>open+'./'+minifyAsset(reference).name+close);
html=html.replace(/(<link\b[^>]*\brel="stylesheet"[^>]*\bhref=")(\.\/[^"]+)(")/g,(_,open,reference,close)=>open+'./'+minifyAsset(reference).name+close);
fs.writeFileSync(path.join(out,'index.html'),html);

// The service worker precaches the hashed files, so it needs the final list.
const workerPath=path.join(out,'service-worker.js');
if(fs.existsSync(workerPath)){
    const precache=['./','./index.html','./manifest.webmanifest',...[...hashed.values()].map(item=>'./'+item.name)];
    const version=crypto.createHash('sha256').update(precache.join('\n')).digest('hex').slice(0,10);
    const worker=fs.readFileSync(workerPath,'utf8').replace(/const PRECACHE_VERSION=.*?;/,`const PRECACHE_VERSION='${version}';`).replace(/const PRECACHE_URLS=\[[\s\S]*?\];/,`const PRECACHE_URLS=${JSON.stringify(precache)};`);
    fs.writeFileSync(workerPath,esbuild.transformSync(worker,{loader:'js',minify:true}).code);
}

// Identifies the build in production: which version and commit are being served.
let commit=null;
try{commit=require('node:child_process').execSync('git rev-parse --short HEAD',{cwd:root,stdio:['ignore','pipe','ignore']}).toString().trim();}catch{}
fs.writeFileSync(path.join(out,'version.json'),JSON.stringify({version:require('../package.json').version,commit,builtAt:new Date().toISOString()},null,2)+'\n');

const total=[...hashed.values()].reduce((sum,item)=>({before:sum.before+item.before,after:sum.after+item.after}),{before:0,after:0});
const kb=bytes=>(bytes/1024).toFixed(0)+' KB';
console.log(`dist/ ready: ${hashed.size} scripts and stylesheets minified and hashed, ${kb(total.before)} → ${kb(total.after)}.`);
