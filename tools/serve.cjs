#!/usr/bin/env node
// Serves the app locally: node tools/serve.cjs [port] [directory]. Defaults: 8765 and the repository root.
// Use dist/ to try a production build. Spotify and capture need http://127.0.0.1, not file://.
const http=require('node:http'),fs=require('node:fs'),path=require('node:path');
const port=Number(process.argv[2]||process.env.PORT||8765);
const root=path.resolve(process.argv[3]||path.join(__dirname,'..'));
const types={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg','.jpeg':'image/jpeg','.webp':'image/webp','.avif':'image/avif','.woff2':'font/woff2','.woff':'font/woff','.ttf':'font/ttf','.mp3':'audio/mpeg','.wav':'audio/wav','.ogg':'audio/ogg','.m4a':'audio/mp4'};
http.createServer((request,response)=>{
    let pathname;
    try{pathname=decodeURIComponent(new URL(request.url,'http://localhost').pathname);}catch{response.writeHead(400);response.end();return;}
    const file=path.resolve(root,'.'+(pathname.endsWith('/')?pathname+'index.html':pathname));
    if(!file.startsWith(root+path.sep)||!fs.existsSync(file)||!fs.statSync(file).isFile()){response.writeHead(404);response.end('Not found');return;}
    response.writeHead(200,{'Content-Type':types[path.extname(file).toLowerCase()]||'application/octet-stream','Cache-Control':'no-cache'});
    fs.createReadStream(file).pipe(response);
}).listen(port,'127.0.0.1',()=>console.log(`Audio Lab: http://127.0.0.1:${port}/ (${root})`));
