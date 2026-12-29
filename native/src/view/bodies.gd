class_name Bodies
extends RefCounted
## What each cabinet looks like past its front: how thick the panel is, what the body behind it is made of and
## what is on its top and sides.

enum {BARE, SLOTS, MESH, FINS, GLASS, SCREWS, HANDLE, LAYERS, SEAM}

const STEEL := "3b3f42"
const GREY := "54585a"
const BROWN := "54453a"
const WALNUT := "5f3b22"
const DEPTH := 140.0 ## The furniture is a little deeper.
const SMALL_DEPTH := 104.0
const DEEPER := 1.35 ## Loudspeakers, over the measures of their cabinets.

## [thickness of the panel, how much smaller the body is, material, colour, top, sides, width of wooden cheeks]
## Without a colour the body has the one of the edges of its front.
const LOOKS := {
	"benchMeter": [11, 6, "METAL", STEEL, SLOTS, SLOTS],
	"benchMeterVintage": [11, 6, "PLAIN", "6d7066", SLOTS, SLOTS],
	"cdPlayer": [9, 4, "METAL", STEEL, SCREWS, SCREWS],
	"streamer": [9, 4, "METAL", STEEL, MESH, SCREWS],
	"crossover": [9, 5, "METAL", STEEL, SCREWS, SCREWS],
	"crossoverVintage": [9, 5, "PLAIN", BROWN, MESH, SCREWS],
	"eqStudio": [10, 6, "METAL", STEEL, SLOTS, SCREWS],
	"eqVintage": [10, 4, "WOOD", WALNUT, BARE, BARE],
	"headphoneAmp4": [12, 5, "METAL", STEEL, SLOTS, SCREWS],
	"integratedBlue": [14, 6, "METAL", "2c3135", MESH, FINS],
	"integratedCompact": [8, 0, "METAL", GREY, SLOTS, SCREWS],
	"integratedMinimal": [10, 0, "PLAIN", "383c3e", MESH, SEAM],
	"integratedSilver": [12, 5, "METAL", "8d7a52", MESH, SLOTS],
	"integratedUtility": [10, 3, "WOOD", WALNUT, SLOTS, BARE],
	"mixer": [10, 6, "METAL", STEEL, SLOTS, SCREWS],
	"mixerVintage": [10, 4, "WOOD", WALNUT, BARE, BARE],
	"powerAmp": [13, 7, "METAL", STEEL, FINS, FINS],
	"powerAurenne220": [12, 3, "WOOD", WALNUT, MESH, BARE],
	"powerBias": [13, 7, "METAL", "34383a", MESH, FINS],
	"powerDual": [13, 7, "METAL", STEEL, FINS, FINS],
	"powerStereo": [10, 6, "METAL", STEEL, MESH, FINS],
	"powerValve": [7, 0, "METAL", "", BARE, SCREWS],
	"powerVintage": [10, 5, "PLAIN", BROWN, MESH, SLOTS],
	"preAurenne220": [10, 0, "WOOD", WALNUT, BARE, BARE],
	"preClassic": [10, 0, "WOOD", WALNUT, SLOTS, BARE],
	"preControl": [12, 0, "METAL", "b4b1a8", SEAM, SEAM],
	"preDisplay": [12, 0, "METAL", "3b3e40", SEAM, SEAM],
	"preGlass": [14, 5, "METAL", "3a3f3f", GLASS, SLOTS],
	"preReference": [16, 6, "METAL", "9a978e", SCREWS, SCREWS],
	"prePrecision": [12, 6, "PLAIN", "55594f", MESH, SLOTS],
	"preamp": [9, 4, "METAL", STEEL, SCREWS, SCREWS],
	"rcaMatrix": [9, 4, "METAL", STEEL, SCREWS, SCREWS],
	"rcaMatrixVintage": [9, 4, "PLAIN", BROWN, SCREWS, SCREWS],
	"rcaSwitch": [9, 4, "METAL", STEEL, SCREWS, SCREWS],
	"rcaSwitchVintage": [9, 4, "PLAIN", BROWN, SCREWS, SCREWS],
	"receiver": [11, 3, "WOOD", WALNUT, SLOTS, BARE],
	"signalGenerator": [10, 6, "METAL", STEEL, SLOTS, SLOTS],
	"signalGeneratorVintage": [10, 6, "PLAIN", "6d7066", SLOTS, HANDLE],
	"speakerSwitch": [9, 4, "METAL", STEEL, SCREWS, SCREWS],
	"speakerSwitchVintage": [9, 4, "PLAIN", BROWN, SCREWS, SCREWS],
	"audioInterface1": [9, 0, "METAL", "9c1f33", SEAM, SEAM],
	"audioInterface2": [11, 0, "METAL", "3a3b3c", SLOTS, SEAM],
	"audioInterface3": [11, 0, "METAL", "303335", SLOTS, SEAM],
	"audioInterface4": [8, 0, "PLAIN", "d2cdb8", SLOTS, BARE, 20],
	"btReceiverA": [8, 3, "PLAIN", "34383a", SEAM, SCREWS],
	"btTransmitterPro": [8, 3, "PLAIN", "34383a", SLOTS, SCREWS],
	"headphoneAmp": [8, 0, "PLAIN", "8d7a52", MESH, BARE, 12],
	"headphoneAmpModern": [8, 2, "METAL", "2a2f33", SLOTS, FINS],
	"phonoConverter": [8, 3, "METAL", GREY, SCREWS, SCREWS],
	"speakerConverter": [8, 3, "METAL", GREY, SLOTS, SCREWS],
	"streamIntegrated": [14, 4, "METAL", "2a3033", SEAM, FINS],
	"tapeDeck": [11, 8, "WOOD", WALNUT, BARE, BARE],
	"turntable": [0, 0, "PLAIN", "", BARE, SCREWS],
	"turntableBelt": [0, 0, "WOOD", "c2955a", BARE, BARE],
	"turntableAutomatic": [0, 0, "PLAIN", "", BARE, SEAM],
	"turntableDirect": [0, 0, "METAL", "", BARE, SEAM],
	"turntableLinear": [9, 0, "WOOD", "6a4629", BARE, BARE],
	"turntableVintage": [0, 0, "PLAIN", "", BARE, BARE, 13],
	# Loudspeakers: thickness of the baffle first.
	"speaker": [8, 0, "", "", SEAM, SEAM],
	"spkPassiveWood": [16, 2, "", "", BARE, BARE],
	"spkActiveMonitor": [16, 2, "", "", BARE, HANDLE],
	"spkPassiveCarbon": [18, 0, "", "", SEAM, SEAM],
	"spkActiveBookshelf": [18, 0, "", "", SEAM, FINS],
	"spkPassiveGridBlack": [14, 2, "", "", BARE, BARE],
	"spkPassiveGridOrange": [14, 2, "", "", BARE, BARE],
	"cdCollection": [0, 0, "", "", BARE, BARE],
	"spkElectrostatic": [8, 3, "", "", BARE, BARE],
	"floorDiamond": [18, 3, "", "", BARE, LAYERS],
	"floorCoax": [22, 0, "", "", SEAM, LAYERS],
	"floorFlax": [22, 0, "", "", SEAM, SEAM],
	"shelfRadiator": [14, 2, "", "", BARE, BARE],
	"shelfCoax": [16, 0, "", "", SEAM, SEAM],
	"shelfWood": [18, 2, "", "", BARE, BARE],
	"shelfTop": [18, 0, "", "", SEAM, SEAM],
	"spkActiveRounded": [14, 0, "", "", SEAM, SEAM],
	"spkActiveCompact": [16, 0, "", "", SEAM, SEAM],
	"subwoofer": [20, 0, "", "", SEAM, SEAM],
	"subwooferCube": [20, 3, "", "", BARE, FINS],
	"subwooferPro": [20, 3, "", "", BARE, HANDLE],
	"subwooferPassive": [20, 0, "", "", SEAM, SEAM],
	"subwooferPassiveVintage": [18, 3, "", "", BARE, HANDLE],
}


static func look(type: String) -> Array:
	var result: Array = LOOKS.get(type, [8, 3, "", "", BARE, BARE]).duplicate()
	if result.size() < 7:
		result.append(0)
	return result
