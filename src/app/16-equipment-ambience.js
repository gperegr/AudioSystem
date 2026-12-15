/* Equipment ambience: light from displays and meter windows, and the settle of newly placed units. */
        // Backlit windows and the colour of their light. Up to four per unit get a halo; the first also
        // spills onto whatever the unit stands on (a shelf, the unit below, the floor).
        const DISPLAY_LIGHT_SOURCES=[
            ['.cd-lcd','#8fe9ff'],['.signal-screen','#7fe3cf'],['.bench-lcd,.bench-screen','#8fe8d6'],
            ['.custom-pre-screen','#a6e0fa'],['.receiver-radio','#f0b44a'],['.poweramp-screen','#68d3fa'],
            ['.stream-screen','#b9d8e6'],['.bt-display','#6fd0ff'],['.integrated-green-window','#7dffa0'],
            ['.integrated-gauge,.extra-vu,.poweramp-meter,.bias-meter','#ffc46b']
        ];
        const DESIGNED_SCREEN_LIGHT={amber:'#ffc46b',blue:'#7fd0ff',green:'#7dffa0',white:'#e8f2ff',red:'#ff7a6b'};
        function mountDisplayLight(dev){
            const el=dev?.el;if(!el?.isConnected)return;
            el.querySelectorAll(':scope > :is(.display-halo,.display-spill)').forEach(node=>node.remove());
            const found=[];
            // A designed unit's screen glows in the colour its owner chose.
            el.querySelectorAll('.designed-screen').forEach(node=>found.push([node,DESIGNED_SCREEN_LIGHT[el.dataset.screenColor]||'#ffc46b']));
            for(const [selector,color] of DISPLAY_LIGHT_SOURCES)el.querySelectorAll(selector).forEach(node=>{if(!found.some(([other])=>other.contains(node)||node.contains(other)))found.push([node,color]);});
            if(!found.length)return;
            const box=el.getBoundingClientRect(),scale=box.width/(el.offsetWidth||1)||1;
            const parts=found.map(([node,color])=>{const rect=node.getBoundingClientRect();return {color,x:(rect.left-box.left)/scale,y:(rect.top-box.top)/scale,width:rect.width/scale,height:rect.height/scale};}).filter(part=>part.width>4&&part.height>4).slice(0,4);
            if(!parts.length)return;
            const make=(className,style)=>{const node=document.createElement('i');node.className=className;node.setAttribute('aria-hidden','true');node.style.cssText=style;el.appendChild(node);};
            parts.forEach(({color,x,y,width,height})=>make('display-halo',`left:${(x-width*.3).toFixed(1)}px;top:${(y-height*.7).toFixed(1)}px;width:${(width*1.6).toFixed(1)}px;height:${(height*2.4).toFixed(1)}px;--display-glow:${color}`));
            const lead=parts[0],spillWidth=Math.max(160,lead.width*2.2);
            make('display-spill',`left:${(lead.x+lead.width/2-spillWidth/2).toFixed(1)}px;width:${spillWidth.toFixed(1)}px;--display-glow:${lead.color}`);
        }

        // A unit dropped on the canvas lands with a little weight while its contact shadow forms.
        function settleDevice(dev){
            const el=dev?.el;
            if(!el?.isConnected||appState.project.restoringProject||powerMotionPreference.matches||el.classList.contains('catalog-placement-preview'))return;
            el.classList.remove('is-settling');void el.offsetWidth;el.classList.add('is-settling');
            setTimeout(()=>el.classList.remove('is-settling'),620);
        }
        // createDevice selects what it adds, so the catalog settles the selected unit right after placing it.
        function settleSelectedDevice(){settleDevice(appState.project.devices[appState.interface.selectedDeviceId]);}
