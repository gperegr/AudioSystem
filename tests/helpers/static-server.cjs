// Serves the repository over HTTP for browser suites that load the app by URL.
// TEST_BASE_URL points them at an existing server instead.
const http=require('node:http'),fs=require('node:fs'),path=require('node:path');

const root=path.resolve(__dirname,'..','..');
const types={'.html':'text/html; charset=utf-8','.js':'application/javascript','.cjs':'application/javascript','.css':'text/css','.json':'application/json','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg','.webp':'image/webp','.woff2':'font/woff2','.ttf':'font/ttf','.mp3':'audio/mpeg','.wav':'audio/wav','.ogg':'audio/ogg'};

async function startAppServer(){
    if(process.env.TEST_BASE_URL)return {url:process.env.TEST_BASE_URL,close:async()=>{}};
    const server=http.createServer((request,response)=>{
        const pathname=decodeURIComponent(new URL(request.url,'http://localhost').pathname);
        const file=path.resolve(root,'.'+(pathname.endsWith('/')?pathname+'index.html':pathname));
        if(!file.startsWith(root+path.sep)||!fs.existsSync(file)||!fs.statSync(file).isFile()){response.writeHead(404);response.end();return;}
        response.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store'});
        fs.createReadStream(file).pipe(response);
    });
    await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
    return {url:`http://127.0.0.1:${server.address().port}/`,close:()=>new Promise(resolve=>server.close(resolve))};
}

module.exports={startAppServer};
