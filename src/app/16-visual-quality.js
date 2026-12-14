/* Visual quality: high keeps every texture and the dynamic light and shadow; low strips them. */
        // Texture images sit inside layered backgrounds next to the gradients that give each part its
        // shape. In low quality only the image layers are replaced by `none`, so the parts keep their
        // shading and colour. The overrides are generated once, from the loaded stylesheets.
        let visualQualityTextureSheet=null;
        function splitSelectorList(text){
            const parts=[];let depth=0,start=0;
            for(let i=0;i<text.length;i++){const c=text[i];if(c==='('||c==='[')depth++;else if(c===')'||c===']')depth--;else if(c===','&&!depth){parts.push(text.slice(start,i));start=i+1;}}
            parts.push(text.slice(start));return parts.map(part=>part.trim()).filter(Boolean);
        }
        function textureOverrideRules(rules){
            let css='';
            for(const rule of rules){
                if(rule.cssRules&&rule.conditionText!==undefined){const inner=textureOverrideRules(rule.cssRules);if(inner)css+=`@media ${rule.conditionText}{${inner}}`;continue;}
                const image=rule.style?.backgroundImage;
                if(!rule.selectorText||!image||!/url\([^)]*textures\//.test(image))continue;
                const stripped=image.replace(/url\((?:"[^"]*textures\/[^"]*"|'[^']*textures\/[^']*'|[^)"']*textures\/[^)]*)\)/g,'none');
                const low=':root[data-visual-quality="low"]';
                const selectors=splitSelectorList(rule.selectorText).map(selector=>selector.startsWith(':root')?low+selector.slice(5):`${low} ${selector}`).join(',');
                css+=`${selectors}{background-image:${stripped}!important;}`;
            }
            return css;
        }
        function ensureTextureOverrides(){
            if(visualQualityTextureSheet)return;
            let css='';
            for(const sheet of document.styleSheets){let rules;try{rules=sheet.cssRules;}catch{continue;}if(sheet.ownerNode?.id==='visual-quality-overrides')continue;css+=textureOverrideRules(rules);}
            visualQualityTextureSheet=document.createElement('style');visualQualityTextureSheet.id='visual-quality-overrides';visualQualityTextureSheet.textContent=css;document.head.appendChild(visualQualityTextureSheet);
        }
        function setVisualQuality(quality){
            quality=quality==='low'?'low':'high';
            appStateStore.actions.setPreference('visualQuality',quality);
            document.documentElement.dataset.visualQuality=quality;
            if(quality==='low')ensureTextureOverrides();
            Hardware.updateLightingDemo();
            syncVisualQualityControls();
        }
        if(appState.preferences.visualQuality==='low')ensureTextureOverrides();
