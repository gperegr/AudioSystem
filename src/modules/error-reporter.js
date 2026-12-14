/* Visible error reporting.
 * Uncaught errors and rejected promises show a short, dismissible notice instead of failing silently,
 * and AppErrors.report(context,error) lets recoverable failures leave a trace in the console.
 * Loaded before every other script so it also sees start-up errors. */
(function(){
    'use strict';
    const recent=new Map(),log=[];
    // Expected browser refusals (autoplay, user-cancelled pickers, aborted fetches) are not faults.
    const benign=error=>['AbortError','NotAllowedError'].includes(error?.name)||/^Script error\.?$/.test(String(error?.message||error||''));
    let region=null;

    function describe(error){
        if(error instanceof Error)return error.message||error.name;
        if(typeof error==='string')return error;
        try{return JSON.stringify(error);}catch{return String(error);}
    }

    function ensureRegion(){
        if(region?.isConnected)return region;
        if(!document.body)return null;
        region=document.createElement('div');
        region.className='app-error-region';
        region.setAttribute('role','status');
        region.setAttribute('aria-live','polite');
        document.body.appendChild(region);
        return region;
    }

    function show(context,message){
        const host=ensureRegion();if(!host)return;
        const key=context+'\n'+message,now=Date.now();
        if(now-(recent.get(key)||0)<10000)return; // the same fault repeating in a loop shows once
        recent.set(key,now);
        while(host.children.length>=3)host.firstElementChild.remove();
        const notice=document.createElement('div');notice.className='app-error-notice';
        const text=document.createElement('div');text.className='app-error-text';
        const title=document.createElement('strong');title.textContent=context;
        const detail=document.createElement('span');detail.textContent=message;
        text.append(title,detail);
        const close=document.createElement('button');close.type='button';close.className='app-error-close';close.setAttribute('aria-label','Fechar aviso');close.textContent='×';
        close.addEventListener('click',()=>notice.remove());
        notice.append(text,close);host.appendChild(notice);
        setTimeout(()=>notice.remove(),12000);
    }

    function report(context,error,{silent=false}={}){
        if(benign(error))return;
        const message=describe(error);
        log.push({context,message,time:Date.now()});if(log.length>50)log.shift();
        console.warn(`[Audio Lab] ${context}:`,error);
        if(!silent)show(context,message);
    }

    window.addEventListener('error',event=>{
        if(!event.error&&!event.message)return; // resource load errors carry neither
        report('Algo deu errado',event.error||event.message);
    });
    window.addEventListener('unhandledrejection',event=>report('Uma operação falhou',event.reason));

    window.AppErrors=Object.freeze({report,get log(){return log.slice();}});
})();
