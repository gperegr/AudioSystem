// Lint configuration. The app is a set of classic browser scripts that share one global scope:
// script.js (generated from src/app/) and the modules in src/modules and src/i18n. Lint the generated
// script.js rather than the sections, which are not valid on their own.
const js=require('@eslint/js');
const globals=require('globals');

// Globals that one classic script defines for the others.
const shared=Object.fromEntries([
    'AppErrors','AudioSystemLanguage','Hardware','GuidedAccess','SpotifyCoverflow','RoomScenes','EquipmentBrands','EquipmentDesigner','BrandLettering',
    'AudioAdapterDesign','CatalogEquipmentIcons','ApplicationState','EquipmentAcoustics','MenuMusic','SignalHistory','OrthogonalCables',
    'Aurenne220Panel','AudioInterfaces','DesktopLayout',
    'AudioInterfaceDesign','AudioSystemApplicationState','AudioLabMenuMusic','Spotify','PhysicalScale',
    // UMD-style modules check for CommonJS so Node tests can load them.
    'module','require'
].map(name=>[name,'readonly']));

module.exports=[
    {ignores:['node_modules/**','dist/**','styles/**','assets/**','standalone/**','src/app/**']},
    js.configs.recommended,
    {
        files:['script.js','src/**/*.js','assets/rooms/scenes.js','service-worker.js'],
        languageOptions:{ecmaVersion:2024,sourceType:'script',globals:{...globals.browser,...shared}},
        rules:{
            // The code base relies on intentionally empty catch blocks for best-effort browser APIs.
            'no-empty':['error',{allowEmptyCatch:true}],
            // Top-level names of classic scripts are globals used by the other scripts.
            'no-unused-vars':['warn',{vars:'local',args:'none',caughtErrors:'none',varsIgnorePattern:'^_'}],
            'no-redeclare':['error',{builtinGlobals:false}],
            'no-useless-assignment':'off',
            // Meter scales use ideographic spaces inside template strings for spacing.
            'no-irregular-whitespace':['error',{skipTemplates:true}],
            // Binary parsers (ID3, FLAC) match NUL bytes on purpose.
            'no-control-regex':'off',
        },
    },
    {files:['service-worker.js'],languageOptions:{globals:{...globals.serviceworker}}},
    {
        files:['tools/**/*.cjs','tests/**/*.cjs','eslint.config.cjs'],
        languageOptions:{ecmaVersion:2024,sourceType:'commonjs',globals:{...globals.node,...globals.browser}},
        // page.evaluate callbacks run in the browser against globals the suites inject, so no-undef cannot judge them.
        rules:{'no-empty':['error',{allowEmptyCatch:true}],'no-unused-vars':['warn',{args:'none',caughtErrors:'none'}],'no-undef':'off'},
    },
];
