// Gathers the English texts of the native app: node tools/native/export-english.cjs
// The dictionary comes from src/i18n/languages.js; english-native.json adds what only the native app says.
// There, a text with %s, %d or %.1f covers every value; %s is translated too.
const fs = require('fs'), path = require('path'), vm = require('vm');
const root = path.resolve(__dirname, '../..');
const source = fs.readFileSync(path.join(root, 'src/i18n/languages.js'), 'utf8');
const end = source.indexOf('    const normalized = value');
const texts = vm.runInNewContext(source.slice(0, end).replace('(() => {', '') + '\nallTranslations;');
const extra = JSON.parse(fs.readFileSync(path.join(__dirname, 'english-native.json'), 'utf8'));
const escape = text => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const patterns = [];
const result = {...texts};
for (const [text, english] of Object.entries(extra.texts)) {
    const places = /%(?:s|d|\.\df|02d|%)/g;
    if (!/%(?:s|d|\.\df|02d)/.test(text)) { result[text] = english; continue; }
    let pattern = '', from = 0;
    for (const place of text.matchAll(places)) {
        pattern += escape(text.slice(from, place.index));
        from = place.index + place[0].length;
        pattern += place[0] === '%%' ? '%' : place[0] === '%s' ? '(.+?)' : '(-?[\\d.,]+)';
    }
    pattern += escape(text.slice(from));
    let index = 0;
    patterns.push([`(?s)^${pattern}$`, english.replace(places, place => place === '%%' ? '%' : (index++, place === '%s' ? `{${index}}` : `$${index}`))]);
}
patterns.push(...extra.patterns);
fs.writeFileSync(path.join(root, 'native/assets/english.json'), JSON.stringify({texts: result, patterns}, null, 1) + '\n');
console.log(Object.keys(result).length + ' texts, ' + patterns.length + ' patterns');
