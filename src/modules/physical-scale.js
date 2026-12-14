/* Physical scale of the canvas.
 * Equipment is drawn to one scale: the standard 430 mm hi-fi chassis is 760 px wide, so 1 mm ≈ 1.767 px.
 * FACES lists the front of every catalog model in millimetres as it is drawn (width × height, including
 * feet, handles and protruding parts). New models should pick real dimensions here first and derive their
 * pixel size from them; tests/equipment-contracts.browser.cjs checks that each model renders at this size. */
const PhysicalScale=(()=>{
    'use strict';
    const CHASSIS_MM=430,CHASSIS_PX=760;
    const PX_PER_MM=CHASSIS_PX/CHASSIS_MM;
    const px=mm=>Math.round(mm*PX_PER_MM);
    const mm=pixels=>Math.round(pixels/PX_PER_MM);
    // Records: 12-inch LP 302 mm, 7-inch single 175 mm.
    const RECORDS=Object.freeze({lp:{mm:302,px:px(302)},single:{mm:175,px:px(175)}});
    const face=(width,height,types)=>Object.fromEntries(types.map(type=>[type,Object.freeze({width,height})]));
    const FACES=Object.freeze({
        ...face(1381,291,['furnitureCoverflow']),
        ...face(951,430,['furnitureTable']),
        ...face(496,447,['spkElectrostatic']),
        ...face(475,158,['furnitureNiche']),
        ...face(475,407,['furnitureRack']),
        ...face(475,475,['furnitureRackTall']),
        ...face(475,634,['furnitureRackSix']),
        ...face(475,775,['furnitureRackSixTall']),
        ...face(430,102,['signalGeneratorVintage', 'signalGenerator', 'preReference', 'preControl', 'preDisplay', 'benchMeter', 'benchMeterVintage', 'receiver', 'powerDual', 'powerBias', 'integratedBlue', 'integratedMinimal', 'integratedSilver', 'integratedUtility', 'mixer', 'mixerVintage', 'powerAmp', 'eqStudio', 'eqVintage']),
        ...face(430,110,['turntableDirect']),
        ...face(430,116,['turntableAutomatic']),
        ...face(430,124,['turntable', 'turntableVintage']),
        ...face(430,127,['preGlass']),
        ...face(430,135,['turntableLinear']),
        ...face(430,136,['cdCollection', 'preAurenne220', 'powerAurenne220', 'powerValve', 'preClassic']),
        ...face(430,68,['cdPlayer', 'preamp', 'streamer', 'integratedCompact', 'headphoneAmp4', 'rcaSwitch', 'rcaSwitchVintage', 'rcaMatrix', 'rcaMatrixVintage', 'speakerSwitch', 'speakerSwitchVintage', 'crossover', 'crossoverVintage', 'powerStereo', 'powerVintage']),
        ...face(430,77,['turntableBelt']),
        ...face(317,119,['prePrecision']),
        ...face(298,344,['subwooferPro']),
        ...face(294,136,['streamIntegrated']),
        ...face(285,156,['pendantLamp']),
        ...face(272,249,['tapeDeck']),
        ...face(260,260,['subwooferPassive', 'subwooferPassiveVintage']),
        ...face(244,244,['subwooferCube']),
        ...face(222,268,['subwoofer']),
        ...face(215,102,['audioInterface2', 'audioInterface3', 'audioInterface4']),
        ...face(215,68,['phonoConverter', 'speakerConverter', 'audioInterface1', 'headphoneAmp', 'headphoneAmpModern', 'btReceiverA', 'btTransmitterPro']),
        ...face(198,231,['headphone', 'hpStudio', 'hpClassic', 'hpKubaDisco2', 'hpOpenRing', 'hpOpenDome', 'hpPlanar', 'hpMonitor', 'hpMax']),
        ...face(192,147,['wallLampDome']),
        ...face(190,317,['spkPassiveGridBlack', 'spkPassiveGridOrange']),
        ...face(170,588,['floorDiamond']),
        ...face(170,634,['floorFlax']),
        ...face(170,702,['floorCoax']),
        ...face(167,246,['shelfRadiator']),
        ...face(158,240,['shelfCoax']),
        ...face(157,258,['spkPassiveWood', 'spkPassiveCarbon', 'spkActiveMonitor', 'spkActiveBookshelf']),
        ...face(157,285,['shelfWood']),
        ...face(152,327,['shelfTop']),
        ...face(141,240,['spkActiveCompact']),
        ...face(130,153,['wallLampCage']),
        ...face(116,193,['spkActiveRounded']),
        ...face(102,44,['adapterRcaP2', 'adapterP2Rca', 'adapterRcaP10', 'adapterP10Rca']),
        ...face(79,120,['speaker']), // legacy model kept for old projects; its drawn width varies with the grille, so tests skip it
        ...face(42,13,['adapterP10P2', 'adapterP2P10']),
    });
    return Object.freeze({PX_PER_MM,CHASSIS_MM,CHASSIS_PX,RECORDS,FACES,px,mm});
})();
if(typeof module!=='undefined')module.exports=PhysicalScale;
