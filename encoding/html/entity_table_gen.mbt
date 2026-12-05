// Copyright 2026 International Digital Economy Academy
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

// Code generated from Go 1.26.5 src/html/entity.go (WHATWG HTML5 named
// character references, including nLt; and nGt;). DO NOT EDIT.

///|
const LONGEST_ENTITY_NAME : Int32 = 31

///|
const LONGEST_LEGACY_ENTITY_NAME : Int32 = 6

///|
const ENTITY_CP1_MASK : Int32 = 0x1FFFFF

///|
const ENTITY_CP2_SHIFT : Int32 = 21

///|
const ENTITY_CP2_MASK : Int32 = 0xF

///|
const ENTITY_LEGACY_BIT : Int32 = 0x2000000

///|
// HTML5 numeric character reference replacements for 0x80..0x9F.
let replacement_table : ReadOnlyArray[Char] = [
  '\u{20AC}', '\u{0081}', '\u{201A}', '\u{0192}', '\u{201E}', '\u{2026}', '\u{2020}',
  '\u{2021}', '\u{02C6}', '\u{2030}', '\u{0160}', '\u{2039}', '\u{0152}', '\u{008D}',
  '\u{017D}', '\u{008F}', '\u{0090}', '\u{2018}', '\u{2019}', '\u{201C}', '\u{201D}',
  '\u{2022}', '\u{2013}', '\u{2014}', '\u{02DC}', '\u{2122}', '\u{0161}', '\u{203A}',
  '\u{0153}', '\u{009D}', '\u{017E}', '\u{0178}',
]

///|
// Distinct second code points for two-codepoint HTML5 named references.
let second_codepoints : ReadOnlyArray[Char] = [
  '\u{0000}', '\u{006A}', '\u{0331}', '\u{0333}', '\u{0338}', '\u{200A}', '\u{20D2}',
  '\u{20E5}', '\u{FE00}',
]

///|
// Cumulative entry offsets for buckets 0..25 ('A'..'Z') and 26..51 ('a'..'z').
let entity_bucket_starts : ReadOnlyArray[UInt16] = [
  0, 19, 31, 65, 119, 144, 152, 173, 185, 210, 217, 225, 284, 293, 364, 387, 406,
  410, 454, 494, 516, 552, 569, 574, 578, 588, 598, 658, 773, 867, 931, 993, 1029,
  1088, 1116, 1166, 1174, 1184, 1336, 1373, 1538, 1591, 1657, 1667, 1769, 1921, 1977,
  2024, 2066, 2077, 2101, 2112, 2125,
]

///|
// Concatenated ASCII suffixes (excluding the first letter) for each bucket.
let entity_bucket_names : ReadOnlyArray[Bytes] = [
  // A
  b"EligMPacutebrevecirccyfrgravelphamacrndogonopfpplyFunctionringscrssigntildeuml",
  // B
   b"ackslasharvarwedcyecauseernoullisetafropfrevescrumpeq",
  // C
   b"HcyOPYacuteapapitalDifferentialDayleyscaroncedilcircconintdotedillaenterDotfrhiircleDotircleMinusirclePlusircleTimeslockwiseContourIntegralloseCurlyDoubleQuoteloseCurlyQuoteolonoloneongruentonintontourIntegralopfoproductounterClockwiseContourIntegralrossscrupupCap",
  // D
   b"DDotrahdJcyScyZcyaggerarrashvcaroncyeleltafriacriticalAcuteiacriticalDotiacriticalDoubleAcuteiacriticalGraveiacriticalTildeiamondifferentialDopfototDototEqualoubleContourIntegraloubleDotoubleDownArrowoubleLeftArrowoubleLeftRightArrowoubleLeftTeeoubleLongLeftArrowoubleLongLeftRightArrowoubleLongRightArrowoubleRightArrowoubleRightTeeoubleUpArrowoubleUpDownArrowoubleVerticalBarownArrowownArrowBarownArrowUpArrowownBreveownLeftRightVectorownLeftTeeVectorownLeftVectorownLeftVectorBarownRightTeeVectorownRightVectorownRightVectorBarownTeeownTeeArrowownarrowscrstrok",
  // E
   b"NGTHacutecaroncirccydotfrgravelementmacrmptySmallSquaremptyVerySmallSquareogonopfpsilonqualqualTildequilibriumscrsimtaumlxistsxponentialE",
  // F
   b"cyfrilledSmallSquareilledVerySmallSquareopforAllouriertrfscr",
  // G
   b"JcyTammaammadbrevecedilcirccydotfrgopfreaterEqualreaterEqualLessreaterFullEqualreaterGreaterreaterLessreaterSlantEqualreaterTildescrt",
  // H
   b"ARDcyacekatcircfrilbertSpaceopforizontalLinescrstrokumpDownHumpumpEqual",
  // I
   b"EcyJligOcyacutecirccydotfrgravemmacrmaginaryImpliesntntegralntersectionnvisibleCommanvisibleTimesogonopfotascrtildeukcyuml",
  // J
   b"circcyfropfscrsercyukcy",
  // K
   b"HcyJcyappacedilcyfropfscr",
  // L
   b"JcyTacuteambdaangaplacetrfarrcaroncedilcyeftAngleBracketeftArroweftArrowBareftArrowRightArroweftCeilingeftDoubleBracketeftDownTeeVectoreftDownVectoreftDownVectorBareftFlooreftRightArroweftRightVectoreftTeeeftTeeArroweftTeeVectoreftTriangleeftTriangleBareftTriangleEqualeftUpDownVectoreftUpTeeVectoreftUpVectoreftUpVectorBareftVectoreftVectorBareftarroweftrightarrowessEqualGreateressFullEqualessGreateressLessessSlantEqualessTildefrlleftarrowmidotongLeftArrowongLeftRightArrowongRightArrowongleftarrowongleftrightarrowongrightarrowopfowerLeftArrowowerRightArrowscrshstrokt",
  // M
   b"apcyediumSpaceellintrffrinusPlusopfscru",
  // N
   b"JcyacutecaroncedilcyegativeMediumSpaceegativeThickSpaceegativeThinSpaceegativeVeryThinSpaceestedGreaterGreaterestedLessLessewLinefroBreakonBreakingSpaceopfototCongruentotCupCapotDoubleVerticalBarotElementotEqualotEqualTildeotExistsotGreaterotGreaterEqualotGreaterFullEqualotGreaterGreaterotGreaterLessotGreaterSlantEqualotGreaterTildeotHumpDownHumpotHumpEqualotLeftTriangleotLeftTriangleBarotLeftTriangleEqualotLessotLessEqualotLessGreaterotLessLessotLessSlantEqualotLessTildeotNestedGreaterGreaterotNestedLessLessotPrecedesotPrecedesEqualotPrecedesSlantEqualotReverseElementotRightTriangleotRightTriangleBarotRightTriangleEqualotSquareSubsetotSquareSubsetEqualotSquareSupersetotSquareSupersetEqualotSubsetotSubsetEqualotSucceedsotSucceedsEqualotSucceedsSlantEqualotSucceedsTildeotSupersetotSupersetEqualotTildeotTildeEqualotTildeFullEqualotTildeTildeotVerticalBarscrtildeu",
  // O
   b"EligacutecirccydblacfrgravemacrmegamicronopfpenCurlyDoubleQuotepenCurlyQuoterscrslashtildetimesumlverBarverBraceverBracketverParenthesis",
  // P
   b"artialDcyfrhiilusMinusoincareplaneopfrrecedesrecedesEqualrecedesSlantEqualrecedesTilderimeroductroportionroportionalscrsi",
  // Q
   b"UOTfropfscr",
  // R
   b"BarrEGacuteangarrarrtlcaroncedilcyeeverseElementeverseEquilibriumeverseUpEquilibriumfrhoightAngleBracketightArrowightArrowBarightArrowLeftArrowightCeilingightDoubleBracketightDownTeeVectorightDownVectorightDownVectorBarightFloorightTeeightTeeArrowightTeeVectorightTriangleightTriangleBarightTriangleEqualightUpDownVectorightUpTeeVectorightUpVectorightUpVectorBarightVectorightVectorBarightarrowopfoundImpliesrightarrowscrshuleDelayed",
  // S
   b"HCHcyHcyOFTcyacuteccaroncedilcirccyfrhortDownArrowhortLeftArrowhortRightArrowhortUpArrowigmamallCircleopfqrtquarequareIntersectionquareSubsetquareSubsetEqualquareSupersetquareSupersetEqualquareUnionscrtarububsetubsetEqualucceedsucceedsEqualucceedsSlantEqualucceedsTildeuchThatumupupersetupersetEqualupset",
  // T
   b"HORNRADESHcyScyabaucaroncedilcyfrhereforehetahickSpacehinSpaceildeildeEqualildeFullEqualildeTildeopfripleDotscrstrok",
  // U
   b"acutearrarrocirbrcybrevecirccydblacfrgravemacrnderBarnderBracenderBracketnderParenthesisnionnionPlusogonopfpArrowpArrowBarpArrowDownArrowpDownArrowpEquilibriumpTeepTeeArrowparrowpdownarrowpperLeftArrowpperRightArrowpsipsilonringscrtildeuml",
  // V
   b"DashbarcydashdashleeerbarerterticalBarerticalLineerticalSeparatorerticalTildeeryThinSpacefropfscrvdash",
  // W
   b"circedgefropfscr",
  // X
   b"friopfscr",
  // Y
   b"AcyIcyUcyacutecirccyfropfscruml",
  // Z
   b"HcyacutecaroncydoteroWidthSpaceetafropfscr",
  // a
   b"acutebreveccEcdcirccutecyeligffrgravelefsymlephlphamacrmalgmpndndandnddndslopendvngngenglengmsdngmsdaangmsdabngmsdacngmsdadngmsdaengmsdafngmsdagngmsdahngrtngrtvbngrtvbdngsphngstngzarrogonopfppEpacirpepidpospproxpproxeqringscrstsympsympeqtildeumlwconintwint",
  // b
   b"Notackcongackepsilonackprimeacksimacksimeqarveearwedarwedgebrkbrktbrkcongcydquoecausecauseemptyvepsiernouetaethetweenfrigcapigcircigcupigodotigoplusigotimesigsqcupigstarigtriangledownigtriangleupiguplusigveeigwedgekarowlacklozengelacksquarelacktrianglelacktriangledownlacktriangleleftlacktrianglerightlanklk12lk14lk34locknenequivnotopfotottomowtieoxDLoxDRoxDloxDroxHoxHDoxHUoxHdoxHuoxULoxURoxUloxUroxVoxVHoxVLoxVRoxVhoxVloxVroxboxoxdLoxdRoxdloxdroxhoxhDoxhUoxhdoxhuoxminusoxplusoxtimesoxuLoxuRoxuloxuroxvoxvHoxvLoxvRoxvhoxvloxvrprimerevervbarscrsemisimsimesolsolbsolhsubullulletumpumpEumpeumpeq",
  // c
   b"acuteapapandapbrcupapcapapcupapdotapsaretaroncapscaroncedilcirccupscupssmdotedilemptyvententerdotfrhcyheckheckmarkhiirirEircirceqirclearrowleftirclearrowrightircledRircledSircledastircledcircircleddashireirfnintirmidirscirlubslubsuitolonoloneoloneqommaommatompompfnomplementomplexesongongdotonintopfoprodopyopysrrarrrossscrsubsubesupsupetdotudarrludarrruepruescularrularrpupupbrcapupcapupcupupdotuporupsurarrurarrmurlyeqprecurlyeqsuccurlyveeurlywedgeurrenurvearrowlefturvearrowrightuveeuwedwconintwintylcty",
  // d
   b"ArrHaraggeraletharrashashvbkarowblaccaroncyddaggerdarrdotseqegeltaemptyvfishtfrharlharriamiamondiamondsuitiamsieigammaisinivivideivideontimesivonxjcylcornlcropollaropfototeqoteqdototminusotplusotsquareoublebarwedgeownarrowowndownarrowsownharpoonleftownharpoonrightrbkarowrcornrcropscrscysolstroktdottritrifuarruharwanglezcyzigrarr",
  // e
   b"DDotDotacuteastercaroncircirccoloncydotefDotfrggravegsgsdotllinterslllslsdotmacrmptymptysetmptyvmspmsp13msp14ngnspogonopfparparslpluspsipsilonpsivqcircqcolonqsimqslantgtrqslantlessqualsquestquivquivDDqvparslrDotrarrscrsdotsimtathumluroxclxistxpectationxponentiale",
  // f
   b"allingdotseqcyemalefiligfligflligfriligjliglatlligltnsnofopforallorkorkvpartintrac12rac13rac14rac15rac16rac18rac23rac25rac34rac35rac38rac45rac56rac58rac78raslrownscr",
  // g
   b"EElacuteammaammadapbrevecirccydoteeleqeqqeqslantesesccesdotesdotoesdotolesleslesfrgggimeljcyllElaljnEnapnapproxneneqneqqnsimopfravescrsimsimesimlttcctcirtdottlPartquesttrapproxtrarrtrdottreqlesstreqqlesstrlesstrsimvertneqqvnE",
  // h
   b"Arrairspalfamiltardcyarrarrcirarrwbarcirceartseartsuitelliperconfrksearowkswarowoarromthtookleftarrowookrightarrowopforbarscrslashstrokybullyphen",
  // i
   b"acuteccirccyecyexclfffrgraveiiiintiintinfiniotajligmacrmagemaglinemagpartmathmofmpednncarenfinnfintienodotntntcalntegersntercalntlarhkntprodocyogonopfotaprodquestscrsinsinEsindotsinssinsvsinvttildeukcyuml",
  // j
   b"circcyfrmathopfscrsercyukcy",
  // k
   b"appaappavcedilcyfrgreenhcyjcyopfscr",
  // l
   b"AarrArrAtailBarrEEgHaracuteaemptyvagranambdaangangdangleapaquoarrarrbarrbfsarrfsarrhkarrlparrplarrsimarrtlatatailateatesbarrbbrkbracebrackbrkebrksldbrkslucaroncedilceilcubcydcadquodquordrdhardrushardsheeftarroweftarrowtaileftharpoondowneftharpoonupeftleftarrowseftrightarroweftrightarrowseftrightharpoonseftrightsquigarroweftthreetimesegeqeqqeqslantesesccesdotesdotoesdotoresgesgesessapproxessdotesseqgtresseqqgtressgtresssimfishtfloorfrggEhardharuharulhblkjcyllarrlcornerlhardltrimidotmoustmoustachenEnapnapproxneneqneqqnsimoangoarrobrkongleftarrowongleftrightarrowongmapstoongrightarrowooparrowleftooparrowrightoparopfoplusotimesowastowbarozozengeozfparparltrarrrcornerrharrhardrmrtrisaquoscrshsimsimesimgsqbsquosquorstrokttcctcirtdotthreetimestlarrtquesttrPartritrietrifurdsharuruharvertneqqvnE",
  // m
   b"DDotacralealtalteseapapstoapstodownapstoleftapstouparkercommacydasheasuredanglefrhoicroididastidciriddotinusinusbinusdinusdulcpldrnplusodelsopfpscrstposuultimapumap",
  // n
   b"GgGtGtvLeftarrowLeftrightarrowLlLtLtvRightarrowVDashVdashablaacuteangapapEapidaposapproxaturaturalaturalsbspbumpbumpecapcaroncedilcongcongdotcupcydasheeArrearhkearrearrowedotequivesearesimexistexistsfrgEgegeqgeqqgeqslantgesgsimgtgtrhArrharrhpariisisdivjcylArrlElarrldrleleftarrowleftrightarrowleqleqqleqslantleslesslsimltltriltriemidopfototinotinEotindototinvaotinvbotinvcotniotnivaotnivbotnivcparparallelparslpartpolintprprcuepreprecpreceqrArrrarrrarrcrarrwrightarrowrtrirtriescsccuescescrshortmidshortparallelsimsimesimeqsmidsparsqsubesqsupesubsubEsubesubsetsubseteqsubseteqqsuccsucceqsupsupEsupesupsetsupseteqsupseteqqtgltildetlgtrianglelefttrianglelefteqtrianglerighttrianglerightequumumeroumspvDashvHarrvapvdashvgevgtvinfinvlArrvlevltvltrievrArrvrtrievsimwArrwarhkwarrwarrowwnear",
  // o
   b"Sacuteastcircirccydashdblacdivdotdsoldeligfcirfrgongravegthbarhmintlarrlcirlcrosslineltmacrmegamicronmidminusopfparperpplusrrarrrdrderrderofrdfrdmrigofrorrslopervscrslashsoltildetimestimesasumlvbar",
  // p
   b"araraarallelarsimarslartcyercnteriodermilerpertenkfrhihivhmmathoneiitchforkivlancklanckhlankvluslusacirlusbluscirlusdolusduluselusmnlussimlustwomointintopfoundrrEraprcuererecrecapproxreccurlyeqreceqrecnapproxrecneqqrecnsimrecsimrimerimesrnErnaprnsimrodrofalarroflinerofsurfroproptorsimrurelscrsiuncsp",
  // q
   b"frintopfprimescruaternionsuatintuestuestequot",
  // r
   b"AarrArrAtailBarrHaraceacuteadicaemptyvangangdangeangleaquoarrarraparrbarrbfsarrcarrfsarrhkarrlparrplarrsimarrtlarrwatailatioationalsbarrbbrkbracebrackbrkebrksldbrkslucaroncedilceilcubcydcadldhardquodquordshealealineealpartealsectegfishtfloorfrhardharuharulhohovightarrowightarrowtailightharpoondownightharpoonupightleftarrowsightleftharpoonsightrightarrowsightsquigarrowightthreetimesingisingdotseqlarrlharlmmoustmoustachenmidoangoarrobrkoparopfoplusotimesparpargtppolintrarrsaquoscrshsqbsquosquorthreetimestritrietriftriltriuluharx",
  // s
   b"acutebquoccEcapcaronccuececedilcirccnEcnapcnsimcpolintcsimcydotdotbdoteeArrearhkearrearrowectemieswaretminusetmnextfrfrownharphchcyhcyhortmidhortparallelhyigmaigmafigmavimimdotimeimeqimgimgEimlimlEimneimplusimrarrlarrmallsetminusmashpmeparslmidmilemtmtemtesoftcyololbolbaropfpadespadesuitparqcapqcapsqcupqcupsqsubqsubeqsubsetqsubseteqqsupqsupeqsupsetqsupseteqququarequarfqufrarrscrsetmnsmilestarftartarftraightepsilontraightphitrnsububEubdotubeubedotubmultubnEubneubplusubrarrubsetubsetequbseteqqubsetnequbsetneqqubsimubsububsupuccuccapproxucccurlyequccequccnapproxuccneqquccnsimuccsimumungupup1up2up3upEupdotupdsubupeupedotuphsoluphsubuplarrupmultupnEupneupplusupsetupsetequpseteqqupsetnequpsetneqqupsimupsubupsupwArrwarhkwarrwarrowwnwarzlig",
  // t
   b"argetaubrkcaroncedilcydotelrecfrhere4hereforehetahetasymhetavhickapproxhicksimhinsphkaphksimhornildeimesimesbimesbarimesdintoeaopopbotopciropfopforkosaprimeraderiangleriangledownriangleleftrianglelefteqriangleqrianglerightrianglerighteqridotrieriminusriplusrisbritimerpeziumscrscyshcystrokwixtwoheadleftarrowwoheadrightarrow",
  // u
   b"ArrHaracutearrbrcybrevecirccydarrdblacdharfishtfrgraveharlharrhblklcornlcornerlcropltrimacrmlogonopfparrowpdownarrowpharpoonleftpharpoonrightpluspsipsihpsilonpuparrowsrcornrcornerrcropringrtriscrtdottildetritrifuarrumlwangle",
  // v
   b"ArrBarBarvDashangrtarepsilonarkappaarnothingarphiarpiarproptoarrarrhoarsigmaarsubsetneqarsubsetneqqarsupsetneqarsupsetneqqarthetaartriangleleftartrianglerightcydasheeeebareeeqelliperbarertfrltrinsubnsupopfproprtriscrsubnEsubnesupnEsupnezigzag",
  // w
   b"circedbaredgeedgeqeierpfropfprreathscr",
  // x
   b"capcirccupdtrifrhArrharrilArrlarrmapnisodotopfoplusotimerArrrarrscrsqcupuplusutriveewedge",
  // y
   b"acuteacycirccyenfricyopfscrucyuml",
  // z
   b"acutecaroncydoteetrfetafrhcyigrarropfscrwjwnj",
]

///|
// Per-bucket byte offsets into `entity_bucket_names[b]`.
let entity_offsets : ReadOnlyArray[UInt16] = [
  0, 4, 6, 11, 16, 20, 22, 24, 29, 33, 37, 39, 43, 46, 58, 62, 65, 70, 75, 78, 0,
  8, 11, 16, 18, 24, 33, 36, 38, 41, 45, 48, 53, 0, 3, 6, 11, 13, 32, 38, 43, 48,
  52, 58, 61, 67, 75, 77, 79, 87, 97, 106, 116, 139, 159, 173, 177, 182, 190, 195,
  209, 212, 220, 250, 254, 257, 259, 264, 0, 1, 8, 11, 14, 17, 22, 25, 29, 34, 36,
  38, 42, 44, 59, 72, 93, 108, 123, 129, 141, 144, 146, 151, 158, 178, 186, 200,
  214, 233, 245, 263, 286, 305, 320, 333, 345, 361, 377, 385, 396, 411, 419, 437,
  453, 466, 482, 499, 513, 530, 536, 547, 555, 558, 563, 0, 2, 4, 9, 14, 18, 20,
  23, 25, 30, 36, 40, 55, 74, 78, 81, 87, 91, 100, 110, 113, 116, 118, 121, 126,
  137, 0, 2, 4, 20, 40, 43, 48, 57, 60, 0, 3, 4, 8, 13, 18, 23, 27, 29, 32, 34, 35,
  38, 49, 64, 79, 92, 102, 118, 129, 132, 133, 0, 5, 9, 11, 15, 17, 28, 31, 44, 47,
  52, 63, 71, 0, 3, 7, 10, 15, 19, 21, 24, 26, 31, 32, 36, 45, 51, 53, 60, 71, 84,
  97, 101, 104, 107, 110, 115, 119, 122, 0, 4, 6, 8, 11, 14, 19, 23, 0, 3, 6, 10,
  15, 17, 19, 22, 25, 0, 3, 4, 9, 14, 17, 26, 29, 34, 39, 41, 56, 64, 75, 93, 103,
  119, 135, 148, 164, 172, 185, 199, 205, 216, 228, 239, 253, 269, 284, 298, 309,
  323, 332, 344, 352, 365, 380, 392, 402, 409, 422, 430, 432, 433, 442, 447, 459,
  476, 489, 501, 518, 531, 534, 547, 561, 564, 566, 571, 572, 0, 2, 4, 14, 22, 24,
  32, 35, 38, 39, 0, 3, 8, 13, 18, 20, 38, 55, 71, 91, 110, 123, 129, 131, 137, 152,
  155, 157, 168, 176, 195, 204, 211, 223, 231, 240, 254, 272, 288, 301, 320, 334,
  348, 359, 373, 390, 409, 415, 426, 439, 449, 465, 476, 498, 514, 524, 539, 559,
  575, 590, 608, 628, 642, 661, 677, 698, 706, 719, 729, 744, 764, 779, 789, 804,
  811, 823, 839, 851, 864, 867, 872, 873, 0, 4, 9, 13, 15, 20, 22, 27, 31, 35, 41,
  44, 63, 76, 77, 80, 85, 90, 95, 98, 104, 112, 122, 136, 0, 7, 9, 11, 13, 14, 22,
  34, 37, 38, 45, 57, 74, 86, 90, 96, 105, 116, 119, 121, 0, 3, 5, 8, 11, 0, 4, 6,
  11, 14, 17, 22, 27, 32, 34, 35, 48, 65, 84, 86, 88, 104, 113, 125, 143, 154, 171,
  188, 202, 219, 228, 235, 247, 260, 272, 287, 304, 320, 335, 347, 362, 372, 385,
  394, 397, 408, 418, 421, 423, 433, 0, 5, 8, 13, 18, 19, 24, 29, 33, 35, 37, 50,
  63, 77, 88, 92, 102, 105, 108, 113, 130, 141, 157, 170, 188, 198, 201, 204, 206,
  211, 221, 228, 240, 257, 269, 276, 278, 280, 287, 299, 304, 0, 4, 8, 12, 15, 17,
  19, 24, 29, 31, 33, 41, 45, 54, 62, 66, 75, 88, 97, 100, 108, 111, 116, 0, 5, 8,
  15, 19, 24, 28, 30, 35, 37, 42, 46, 53, 62, 73, 88, 92, 100, 104, 107, 113, 122,
  137, 147, 159, 163, 172, 178, 188, 201, 215, 218, 224, 228, 231, 236, 239, 0, 4,
  7, 9, 13, 18, 20, 25, 28, 38, 49, 65, 77, 89, 91, 94, 97, 102, 0, 4, 8, 10, 13,
  16, 0, 2, 3, 6, 9, 0, 3, 6, 9, 14, 18, 20, 22, 25, 28, 31, 0, 3, 8, 13, 15, 18,
  31, 34, 36, 39, 42, 0, 5, 10, 11, 13, 15, 19, 23, 25, 29, 30, 32, 37, 43, 47, 51,
  55, 59, 61, 63, 68, 71, 78, 81, 83, 86, 90, 95, 102, 109, 116, 123, 130, 137, 144,
  151, 155, 161, 168, 173, 177, 183, 187, 190, 191, 193, 198, 200, 203, 206, 211,
  218, 222, 225, 227, 231, 237, 242, 245, 252, 256, 0, 3, 10, 20, 28, 34, 42, 47,
  52, 59, 62, 69, 73, 75, 79, 84, 90, 96, 100, 105, 108, 111, 117, 119, 124, 130,
  135, 141, 148, 156, 163, 169, 183, 195, 202, 207, 214, 219, 230, 240, 252, 268,
  284, 301, 305, 309, 313, 317, 321, 323, 329, 332, 335, 337, 342, 347, 351, 355,
  359, 363, 366, 370, 374, 378, 382, 386, 390, 394, 398, 401, 405, 409, 413, 417,
  421, 425, 430, 434, 438, 442, 446, 449, 453, 457, 461, 465, 472, 478, 485, 489,
  493, 497, 501, 504, 508, 512, 516, 520, 524, 528, 533, 537, 542, 545, 549, 552,
  556, 559, 563, 570, 573, 578, 581, 585, 589, 594, 0, 5, 7, 12, 19, 24, 29, 34,
  37, 41, 45, 49, 54, 59, 63, 67, 73, 76, 80, 86, 89, 97, 99, 102, 106, 114, 116,
  118, 121, 124, 129, 143, 158, 165, 172, 181, 191, 201, 204, 211, 216, 222, 226,
  233, 237, 242, 248, 252, 257, 260, 265, 274, 282, 285, 291, 296, 299, 304, 307,
  312, 316, 320, 323, 326, 330, 333, 337, 341, 347, 353, 357, 361, 366, 372, 374,
  381, 386, 391, 396, 400, 403, 408, 414, 424, 434, 441, 450, 455, 468, 482, 486,
  490, 497, 501, 506, 0, 3, 6, 11, 16, 19, 22, 26, 32, 36, 41, 43, 44, 50, 54, 60,
  62, 66, 72, 77, 79, 83, 87, 90, 96, 106, 110, 112, 118, 122, 124, 129, 141, 146,
  149, 154, 159, 164, 167, 169, 173, 180, 187, 193, 201, 214, 222, 235, 249, 264,
  271, 276, 281, 284, 287, 290, 295, 299, 302, 306, 310, 314, 320, 323, 330, 0, 4,
  7, 12, 17, 22, 25, 29, 34, 36, 39, 40, 44, 46, 47, 52, 54, 59, 60, 67, 69, 71,
  76, 80, 84, 91, 96, 99, 104, 109, 111, 114, 118, 121, 124, 129, 133, 136, 142,
  146, 151, 157, 161, 170, 180, 185, 190, 194, 200, 207, 211, 215, 218, 222, 225,
  227, 229, 232, 235, 238, 242, 252, 263, 0, 12, 14, 19, 24, 28, 33, 35, 39, 43,
  46, 50, 54, 57, 60, 65, 68, 72, 79, 84, 89, 94, 99, 104, 109, 114, 119, 124, 129,
  134, 139, 144, 149, 154, 158, 162, 165, 0, 1, 3, 8, 12, 17, 19, 24, 28, 30, 33,
  34, 36, 38, 41, 48, 50, 54, 59, 65, 72, 75, 80, 82, 83, 85, 89, 92, 93, 95, 97,
  99, 101, 104, 111, 113, 116, 120, 124, 127, 131, 134, 137, 141, 145, 146, 149,
  153, 157, 162, 168, 176, 181, 186, 194, 203, 209, 214, 222, 225, 0, 3, 8, 11, 16,
  21, 24, 30, 34, 37, 41, 46, 54, 59, 64, 66, 73, 80, 84, 89, 101, 114, 117, 122,
  125, 130, 135, 140, 145, 0, 5, 6, 10, 12, 15, 19, 21, 23, 28, 29, 34, 38, 43, 47,
  51, 55, 59, 66, 73, 77, 80, 84, 85, 90, 94, 101, 106, 108, 113, 120, 127, 134,
  140, 143, 147, 150, 153, 157, 162, 165, 168, 172, 178, 182, 187, 191, 192, 197,
  201, 204, 0, 4, 6, 8, 12, 15, 18, 23, 27, 0, 4, 9, 14, 16, 18, 23, 26, 29, 32,
  35, 0, 4, 7, 12, 16, 17, 19, 22, 27, 34, 39, 44, 47, 51, 56, 58, 62, 65, 69, 75,
  80, 85, 90, 95, 101, 106, 108, 113, 116, 120, 124, 128, 133, 138, 142, 148, 154,
  159, 164, 168, 171, 173, 176, 180, 185, 191, 198, 201, 202, 210, 222, 236, 248,
  261, 274, 288, 304, 322, 335, 337, 339, 342, 349, 351, 355, 360, 366, 373, 376,
  381, 390, 396, 404, 413, 419, 425, 430, 435, 437, 438, 440, 444, 448, 453, 457,
  460, 461, 465, 472, 477, 481, 486, 491, 500, 502, 505, 512, 514, 517, 521, 525,
  529, 533, 537, 549, 566, 575, 588, 600, 613, 617, 620, 625, 631, 636, 641, 643,
  649, 652, 655, 660, 664, 671, 675, 680, 682, 686, 691, 694, 696, 699, 703, 707,
  710, 714, 719, 724, 725, 728, 732, 736, 741, 746, 751, 757, 762, 765, 769, 773,
  780, 786, 794, 797, 0, 4, 7, 10, 13, 19, 21, 26, 35, 44, 51, 56, 61, 63, 67, 79,
  81, 83, 87, 89, 94, 99, 104, 108, 113, 118, 124, 127, 130, 135, 140, 143, 144,
  147, 152, 153, 160, 164, 0, 2, 4, 7, 16, 30, 32, 34, 37, 47, 52, 57, 61, 66, 69,
  71, 74, 78, 82, 88, 92, 98, 105, 108, 112, 117, 120, 125, 130, 134, 141, 144, 146,
  150, 151, 155, 160, 164, 170, 174, 179, 184, 188, 193, 199, 201, 203, 205, 208,
  212, 220, 223, 227, 229, 232, 236, 240, 244, 245, 247, 250, 252, 255, 259, 261,
  265, 268, 270, 279, 293, 296, 300, 308, 311, 315, 319, 321, 325, 330, 333, 336,
  338, 342, 347, 354, 360, 366, 372, 376, 382, 388, 394, 397, 405, 410, 414, 420,
  422, 427, 430, 434, 440, 444, 448, 453, 458, 468, 472, 477, 479, 484, 487, 490,
  498, 511, 514, 518, 523, 527, 531, 537, 543, 546, 550, 554, 560, 568, 577, 581,
  587, 590, 594, 598, 604, 612, 621, 624, 629, 632, 644, 658, 671, 686, 687, 689,
  694, 698, 703, 708, 711, 716, 719, 722, 728, 733, 736, 739, 745, 750, 756, 760,
  764, 769, 773, 779, 784, 0, 1, 6, 9, 12, 16, 18, 22, 27, 30, 33, 38, 42, 46, 48,
  51, 56, 58, 62, 64, 67, 71, 75, 81, 85, 87, 91, 95, 101, 104, 109, 112, 115, 119,
  123, 124, 128, 130, 134, 140, 143, 146, 151, 154, 160, 162, 165, 170, 173, 178,
  183, 190, 193, 197, 0, 2, 5, 12, 17, 21, 24, 26, 31, 36, 41, 44, 50, 52, 54, 57,
  62, 66, 67, 75, 77, 82, 88, 93, 96, 103, 107, 113, 118, 123, 127, 132, 138, 144,
  145, 152, 155, 159, 160, 162, 165, 169, 171, 174, 183, 193, 198, 208, 215, 222,
  228, 232, 237, 240, 244, 249, 252, 259, 266, 273, 276, 281, 285, 290, 293, 295,
  300, 0, 2, 5, 8, 13, 16, 26, 32, 36, 42, 45, 0, 4, 7, 12, 16, 19, 22, 27, 31, 38,
  41, 45, 49, 54, 58, 61, 66, 70, 76, 80, 85, 90, 95, 100, 106, 111, 115, 120, 124,
  132, 136, 140, 145, 150, 154, 160, 166, 171, 176, 180, 183, 185, 188, 194, 198,
  203, 206, 209, 215, 222, 226, 229, 231, 236, 241, 243, 247, 251, 256, 258, 261,
  270, 283, 298, 311, 325, 341, 356, 370, 384, 387, 398, 402, 406, 408, 413, 422,
  426, 430, 434, 438, 442, 445, 450, 456, 459, 464, 471, 475, 480, 483, 485, 488,
  492, 497, 502, 507, 510, 514, 518, 525, 531, 532, 0, 5, 9, 10, 12, 15, 20, 24,
  26, 31, 35, 38, 42, 47, 54, 58, 60, 63, 67, 71, 75, 80, 84, 90, 93, 96, 101, 108,
  112, 115, 117, 122, 126, 131, 134, 141, 153, 155, 159, 164, 169, 171, 176, 179,
  183, 186, 190, 193, 197, 201, 207, 213, 217, 229, 234, 241, 244, 248, 250, 253,
  257, 262, 264, 267, 272, 275, 280, 288, 291, 295, 300, 304, 309, 313, 318, 325,
  334, 338, 343, 350, 359, 361, 366, 371, 374, 378, 381, 386, 391, 396, 399, 403,
  417, 427, 431, 433, 436, 441, 444, 450, 456, 460, 464, 470, 476, 481, 488, 496,
  504, 513, 518, 523, 528, 531, 540, 550, 555, 565, 572, 579, 585, 587, 590, 592,
  595, 598, 601, 604, 609, 615, 618, 624, 630, 636, 642, 648, 652, 656, 662, 667,
  674, 682, 690, 699, 704, 709, 714, 718, 723, 727, 733, 738, 742, 0, 5, 7, 10, 15,
  20, 22, 25, 30, 32, 37, 45, 49, 56, 61, 71, 78, 83, 87, 92, 96, 100, 104, 109,
  116, 121, 124, 127, 129, 134, 139, 142, 148, 151, 156, 160, 167, 178, 189, 202,
  210, 222, 236, 241, 244, 251, 257, 261, 267, 274, 277, 280, 284, 289, 293, 308,
  324, 0, 3, 6, 11, 14, 18, 23, 27, 29, 33, 38, 42, 47, 49, 54, 58, 62, 66, 71, 78,
  83, 87, 91, 93, 97, 100, 106, 116, 128, 141, 145, 148, 152, 158, 167, 172, 179,
  184, 188, 192, 195, 199, 204, 207, 211, 215, 218, 224, 0, 3, 6, 10, 14, 19, 28,
  35, 44, 49, 53, 61, 64, 69, 76, 87, 99, 110, 122, 129, 143, 158, 160, 164, 166,
  171, 175, 180, 185, 188, 190, 194, 198, 202, 205, 209, 213, 216, 221, 226, 231,
  236, 242, 0, 4, 9, 13, 18, 23, 25, 28, 29, 30, 35, 38, 0, 3, 7, 10, 14, 16, 20,
  24, 25, 29, 33, 36, 39, 43, 46, 51, 56, 60, 64, 67, 72, 77, 81, 84, 89, 0, 5, 8,
  12, 14, 16, 18, 21, 24, 27, 30, 33, 0, 5, 10, 12, 15, 20, 23, 25, 28, 34, 37, 40,
  42, 45,
]

///|
// Packed values: cp1 (bits 0..20) | cp2_idx (bits 21..24) | legacy (bit 25).
let entity_values : ReadOnlyArray[Int32] = [
  0x20000C6, 0x2000026, 0x20000C1, 0x102, 0x20000C2, 0x410, 0x1D504, 0x20000C0, 0x391,
  0x100, 0x2A53, 0x104, 0x1D538, 0x2061, 0x20000C5, 0x1D49C, 0x2254, 0x20000C3, 0x20000C4,
  0x2216, 0x2AE7, 0x2306, 0x411, 0x2235, 0x212C, 0x392, 0x1D505, 0x1D539, 0x2D8,
  0x212C, 0x224E, 0x427, 0x20000A9, 0x106, 0x22D2, 0x2145, 0x212D, 0x10C, 0x20000C7,
  0x108, 0x2230, 0x10A, 0xB8, 0xB7, 0x212D, 0x3A7, 0x2299, 0x2296, 0x2295, 0x2297,
  0x2232, 0x201D, 0x2019, 0x2237, 0x2A74, 0x2261, 0x222F, 0x222E, 0x2102, 0x2210,
  0x2233, 0x2A2F, 0x1D49E, 0x22D3, 0x224D, 0x2145, 0x2911, 0x402, 0x405, 0x40F, 0x2021,
  0x21A1, 0x2AE4, 0x10E, 0x414, 0x2207, 0x394, 0x1D507, 0xB4, 0x2D9, 0x2DD, 0x60,
  0x2DC, 0x22C4, 0x2146, 0x1D53B, 0xA8, 0x20DC, 0x2250, 0x222F, 0xA8, 0x21D3, 0x21D0,
  0x21D4, 0x2AE4, 0x27F8, 0x27FA, 0x27F9, 0x21D2, 0x22A8, 0x21D1, 0x21D5, 0x2225,
  0x2193, 0x2913, 0x21F5, 0x311, 0x2950, 0x295E, 0x21BD, 0x2956, 0x295F, 0x21C1,
  0x2957, 0x22A4, 0x21A7, 0x21D3, 0x1D49F, 0x110, 0x14A, 0x20000D0, 0x20000C9, 0x11A,
  0x20000CA, 0x42D, 0x116, 0x1D508, 0x20000C8, 0x2208, 0x112, 0x25FB, 0x25AB, 0x118,
  0x1D53C, 0x395, 0x2A75, 0x2242, 0x21CC, 0x2130, 0x2A73, 0x397, 0x20000CB, 0x2203,
  0x2147, 0x424, 0x1D509, 0x25FC, 0x25AA, 0x1D53D, 0x2200, 0x2131, 0x2131, 0x403,
  0x200003E, 0x393, 0x3DC, 0x11E, 0x122, 0x11C, 0x413, 0x120, 0x1D50A, 0x22D9, 0x1D53E,
  0x2265, 0x22DB, 0x2267, 0x2AA2, 0x2277, 0x2A7E, 0x2273, 0x1D4A2, 0x226B, 0x42A,
  0x2C7, 0x5E, 0x124, 0x210C, 0x210B, 0x210D, 0x2500, 0x210B, 0x126, 0x224E, 0x224F,
  0x415, 0x132, 0x401, 0x20000CD, 0x20000CE, 0x418, 0x130, 0x2111, 0x20000CC, 0x2111,
  0x12A, 0x2148, 0x21D2, 0x222C, 0x222B, 0x22C2, 0x2063, 0x2062, 0x12E, 0x1D540,
  0x399, 0x2110, 0x128, 0x406, 0x20000CF, 0x134, 0x419, 0x1D50D, 0x1D541, 0x1D4A5,
  0x408, 0x404, 0x425, 0x40C, 0x39A, 0x136, 0x41A, 0x1D50E, 0x1D542, 0x1D4A6, 0x409,
  0x200003C, 0x139, 0x39B, 0x27EA, 0x2112, 0x219E, 0x13D, 0x13B, 0x41B, 0x27E8, 0x2190,
  0x21E4, 0x21C6, 0x2308, 0x27E6, 0x2961, 0x21C3, 0x2959, 0x230A, 0x2194, 0x294E,
  0x22A3, 0x21A4, 0x295A, 0x22B2, 0x29CF, 0x22B4, 0x2951, 0x2960, 0x21BF, 0x2958,
  0x21BC, 0x2952, 0x21D0, 0x21D4, 0x22DA, 0x2266, 0x2276, 0x2AA1, 0x2A7D, 0x2272,
  0x1D50F, 0x22D8, 0x21DA, 0x13F, 0x27F5, 0x27F7, 0x27F6, 0x27F8, 0x27FA, 0x27F9,
  0x1D543, 0x2199, 0x2198, 0x2112, 0x21B0, 0x141, 0x226A, 0x2905, 0x41C, 0x205F,
  0x2133, 0x1D510, 0x2213, 0x1D544, 0x2133, 0x39C, 0x40A, 0x143, 0x147, 0x145, 0x41D,
  0x200B, 0x200B, 0x200B, 0x200B, 0x226B, 0x226A, 0xA, 0x1D511, 0x2060, 0xA0, 0x2115,
  0x2AEC, 0x2262, 0x226D, 0x2226, 0x2209, 0x2260, 0x802242, 0x2204, 0x226F, 0x2271,
  0x802267, 0x80226B, 0x2279, 0x802A7E, 0x2275, 0x80224E, 0x80224F, 0x22EA, 0x8029CF,
  0x22EC, 0x226E, 0x2270, 0x2278, 0x80226A, 0x802A7D, 0x2274, 0x802AA2, 0x802AA1,
  0x2280, 0x802AAF, 0x22E0, 0x220C, 0x22EB, 0x8029D0, 0x22ED, 0x80228F, 0x22E2, 0x802290,
  0x22E3, 0xC02282, 0x2288, 0x2281, 0x802AB0, 0x22E1, 0x80227F, 0xC02283, 0x2289,
  0x2241, 0x2244, 0x2247, 0x2249, 0x2224, 0x1D4A9, 0x20000D1, 0x39D, 0x152, 0x20000D3,
  0x20000D4, 0x41E, 0x150, 0x1D512, 0x20000D2, 0x14C, 0x3A9, 0x39F, 0x1D546, 0x201C,
  0x2018, 0x2A54, 0x1D4AA, 0x20000D8, 0x20000D5, 0x2A37, 0x20000D6, 0x203E, 0x23DE,
  0x23B4, 0x23DC, 0x2202, 0x41F, 0x1D513, 0x3A6, 0x3A0, 0xB1, 0x210C, 0x2119, 0x2ABB,
  0x227A, 0x2AAF, 0x227C, 0x227E, 0x2033, 0x220F, 0x2237, 0x221D, 0x1D4AB, 0x3A8,
  0x2000022, 0x1D514, 0x211A, 0x1D4AC, 0x2910, 0x20000AE, 0x154, 0x27EB, 0x21A0,
  0x2916, 0x158, 0x156, 0x420, 0x211C, 0x220B, 0x21CB, 0x296F, 0x211C, 0x3A1, 0x27E9,
  0x2192, 0x21E5, 0x21C4, 0x2309, 0x27E7, 0x295D, 0x21C2, 0x2955, 0x230B, 0x22A2,
  0x21A6, 0x295B, 0x22B3, 0x29D0, 0x22B5, 0x294F, 0x295C, 0x21BE, 0x2954, 0x21C0,
  0x2953, 0x21D2, 0x211D, 0x2970, 0x21DB, 0x211B, 0x21B1, 0x29F4, 0x429, 0x428, 0x42C,
  0x15A, 0x2ABC, 0x160, 0x15E, 0x15C, 0x421, 0x1D516, 0x2193, 0x2190, 0x2192, 0x2191,
  0x3A3, 0x2218, 0x1D54A, 0x221A, 0x25A1, 0x2293, 0x228F, 0x2291, 0x2290, 0x2292,
  0x2294, 0x1D4AE, 0x22C6, 0x22D0, 0x22D0, 0x2286, 0x227B, 0x2AB0, 0x227D, 0x227F,
  0x220B, 0x2211, 0x22D1, 0x2283, 0x2287, 0x22D1, 0x20000DE, 0x2122, 0x40B, 0x426,
  0x9, 0x3A4, 0x164, 0x162, 0x422, 0x1D517, 0x2234, 0x398, 0xA0205F, 0x2009, 0x223C,
  0x2243, 0x2245, 0x2248, 0x1D54B, 0x20DB, 0x1D4AF, 0x166, 0x20000DA, 0x219F, 0x2949,
  0x40E, 0x16C, 0x20000DB, 0x423, 0x170, 0x1D518, 0x20000D9, 0x16A, 0x5F, 0x23DF,
  0x23B5, 0x23DD, 0x22C3, 0x228E, 0x172, 0x1D54C, 0x2191, 0x2912, 0x21C5, 0x2195,
  0x296E, 0x22A5, 0x21A5, 0x21D1, 0x21D5, 0x2196, 0x2197, 0x3D2, 0x3A5, 0x16E, 0x1D4B0,
  0x168, 0x20000DC, 0x22AB, 0x2AEB, 0x412, 0x22A9, 0x2AE6, 0x22C1, 0x2016, 0x2016,
  0x2223, 0x7C, 0x2758, 0x2240, 0x200A, 0x1D519, 0x1D54D, 0x1D4B1, 0x22AA, 0x174,
  0x22C0, 0x1D51A, 0x1D54E, 0x1D4B2, 0x1D51B, 0x39E, 0x1D54F, 0x1D4B3, 0x42F, 0x407,
  0x42E, 0x20000DD, 0x176, 0x42B, 0x1D51C, 0x1D550, 0x1D4B4, 0x178, 0x416, 0x179,
  0x17D, 0x417, 0x17B, 0x200B, 0x396, 0x2128, 0x2124, 0x1D4B5, 0x20000E1, 0x103,
  0x223E, 0x60223E, 0x223F, 0x20000E2, 0x20000B4, 0x430, 0x20000E6, 0x2061, 0x1D51E,
  0x20000E0, 0x2135, 0x2135, 0x3B1, 0x101, 0x2A3F, 0x2000026, 0x2227, 0x2A55, 0x2A5C,
  0x2A58, 0x2A5A, 0x2220, 0x29A4, 0x2220, 0x2221, 0x29A8, 0x29A9, 0x29AA, 0x29AB,
  0x29AC, 0x29AD, 0x29AE, 0x29AF, 0x221F, 0x22BE, 0x299D, 0x2222, 0xC5, 0x237C, 0x105,
  0x1D552, 0x2248, 0x2A70, 0x2A6F, 0x224A, 0x224B, 0x27, 0x2248, 0x224A, 0x20000E5,
  0x1D4B6, 0x2A, 0x2248, 0x224D, 0x20000E3, 0x20000E4, 0x2233, 0x2A11, 0x2AED, 0x224C,
  0x3F6, 0x2035, 0x223D, 0x22CD, 0x22BD, 0x2305, 0x2305, 0x23B5, 0x23B6, 0x224C,
  0x431, 0x201E, 0x2235, 0x2235, 0x29B0, 0x3F6, 0x212C, 0x3B2, 0x2136, 0x226C, 0x1D51F,
  0x22C2, 0x25EF, 0x22C3, 0x2A00, 0x2A01, 0x2A02, 0x2A06, 0x2605, 0x25BD, 0x25B3,
  0x2A04, 0x22C1, 0x22C0, 0x290D, 0x29EB, 0x25AA, 0x25B4, 0x25BE, 0x25C2, 0x25B8,
  0x2423, 0x2592, 0x2591, 0x2593, 0x2588, 0xE0003D, 0xE02261, 0x2310, 0x1D553, 0x22A5,
  0x22A5, 0x22C8, 0x2557, 0x2554, 0x2556, 0x2553, 0x2550, 0x2566, 0x2569, 0x2564,
  0x2567, 0x255D, 0x255A, 0x255C, 0x2559, 0x2551, 0x256C, 0x2563, 0x2560, 0x256B,
  0x2562, 0x255F, 0x29C9, 0x2555, 0x2552, 0x2510, 0x250C, 0x2500, 0x2565, 0x2568,
  0x252C, 0x2534, 0x229F, 0x229E, 0x22A0, 0x255B, 0x2558, 0x2518, 0x2514, 0x2502,
  0x256A, 0x2561, 0x255E, 0x253C, 0x2524, 0x251C, 0x2035, 0x2D8, 0x20000A6, 0x1D4B7,
  0x204F, 0x223D, 0x22CD, 0x5C, 0x29C5, 0x27C8, 0x2022, 0x2022, 0x224E, 0x2AAE, 0x224F,
  0x224F, 0x107, 0x2229, 0x2A44, 0x2A49, 0x2A4B, 0x2A47, 0x2A40, 0x1002229, 0x2041,
  0x2C7, 0x2A4D, 0x10D, 0x20000E7, 0x109, 0x2A4C, 0x2A50, 0x10B, 0x20000B8, 0x29B2,
  0x20000A2, 0xB7, 0x1D520, 0x447, 0x2713, 0x2713, 0x3C7, 0x25CB, 0x29C3, 0x2C6,
  0x2257, 0x21BA, 0x21BB, 0xAE, 0x24C8, 0x229B, 0x229A, 0x229D, 0x2257, 0x2A10, 0x2AEF,
  0x29C2, 0x2663, 0x2663, 0x3A, 0x2254, 0x2254, 0x2C, 0x40, 0x2201, 0x2218, 0x2201,
  0x2102, 0x2245, 0x2A6D, 0x222E, 0x1D554, 0x2210, 0x20000A9, 0x2117, 0x21B5, 0x2717,
  0x1D4B8, 0x2ACF, 0x2AD1, 0x2AD0, 0x2AD2, 0x22EF, 0x2938, 0x2935, 0x22DE, 0x22DF,
  0x21B6, 0x293D, 0x222A, 0x2A48, 0x2A46, 0x2A4A, 0x228D, 0x2A45, 0x100222A, 0x21B7,
  0x293C, 0x22DE, 0x22DF, 0x22CE, 0x22CF, 0x20000A4, 0x21B6, 0x21B7, 0x22CE, 0x22CF,
  0x2232, 0x2231, 0x232D, 0x21D3, 0x2965, 0x2020, 0x2138, 0x2193, 0x2010, 0x22A3,
  0x290F, 0x2DD, 0x10F, 0x434, 0x2146, 0x2021, 0x21CA, 0x2A77, 0x20000B0, 0x3B4,
  0x29B1, 0x297F, 0x1D521, 0x21C3, 0x21C2, 0x22C4, 0x22C4, 0x2666, 0x2666, 0xA8,
  0x3DD, 0x22F2, 0xF7, 0x20000F7, 0x22C7, 0x22C7, 0x452, 0x231E, 0x230D, 0x24, 0x1D555,
  0x2D9, 0x2250, 0x2251, 0x2238, 0x2214, 0x22A1, 0x2306, 0x2193, 0x21CA, 0x21C3,
  0x21C2, 0x2910, 0x231F, 0x230C, 0x1D4B9, 0x455, 0x29F6, 0x111, 0x22F1, 0x25BF,
  0x25BE, 0x21F5, 0x296F, 0x29A6, 0x45F, 0x27FF, 0x2A77, 0x2251, 0x20000E9, 0x2A6E,
  0x11B, 0x2256, 0x20000EA, 0x2255, 0x44D, 0x117, 0x2147, 0x2252, 0x1D522, 0x2A9A,
  0x20000E8, 0x2A96, 0x2A98, 0x2A99, 0x23E7, 0x2113, 0x2A95, 0x2A97, 0x113, 0x2205,
  0x2205, 0x2205, 0x2003, 0x2004, 0x2005, 0x14B, 0x2002, 0x119, 0x1D556, 0x22D5,
  0x29E3, 0x2A71, 0x3B5, 0x3B5, 0x3F5, 0x2256, 0x2255, 0x2242, 0x2A96, 0x2A95, 0x3D,
  0x225F, 0x2261, 0x2A78, 0x29E5, 0x2253, 0x2971, 0x212F, 0x2250, 0x2242, 0x3B7,
  0x20000F0, 0x20000EB, 0x20AC, 0x21, 0x2203, 0x2130, 0x2147, 0x2252, 0x444, 0x2640,
  0xFB03, 0xFB00, 0xFB04, 0x1D523, 0xFB01, 0x200066, 0x266D, 0xFB02, 0x25B1, 0x192,
  0x1D557, 0x2200, 0x22D4, 0x2AD9, 0x2A0D, 0x20000BD, 0x2153, 0x20000BC, 0x2155,
  0x2159, 0x215B, 0x2154, 0x2156, 0x20000BE, 0x2157, 0x215C, 0x2158, 0x215A, 0x215D,
  0x215E, 0x2044, 0x2322, 0x1D4BB, 0x2267, 0x2A8C, 0x1F5, 0x3B3, 0x3DD, 0x2A86, 0x11F,
  0x11D, 0x433, 0x121, 0x2265, 0x22DB, 0x2265, 0x2267, 0x2A7E, 0x2A7E, 0x2AA9, 0x2A80,
  0x2A82, 0x2A84, 0x10022DB, 0x2A94, 0x1D524, 0x226B, 0x22D9, 0x2137, 0x453, 0x2277,
  0x2A92, 0x2AA5, 0x2AA4, 0x2269, 0x2A8A, 0x2A8A, 0x2A88, 0x2A88, 0x2269, 0x22E7,
  0x1D558, 0x60, 0x210A, 0x2273, 0x2A8E, 0x2A90, 0x200003E, 0x2AA7, 0x2A7A, 0x22D7,
  0x2995, 0x2A7C, 0x2A86, 0x2978, 0x22D7, 0x22DB, 0x2A8C, 0x2277, 0x2273, 0x1002269,
  0x1002269, 0x21D4, 0x200A, 0xBD, 0x210B, 0x44A, 0x2194, 0x2948, 0x21AD, 0x210F,
  0x125, 0x2665, 0x2665, 0x2026, 0x22B9, 0x1D525, 0x2925, 0x2926, 0x21FF, 0x223B,
  0x21A9, 0x21AA, 0x1D559, 0x2015, 0x1D4BD, 0x210F, 0x127, 0x2043, 0x2010, 0x20000ED,
  0x2063, 0x20000EE, 0x438, 0x435, 0x20000A1, 0x21D4, 0x1D526, 0x20000EC, 0x2148,
  0x2A0C, 0x222D, 0x29DC, 0x2129, 0x133, 0x12B, 0x2111, 0x2110, 0x2111, 0x131, 0x22B7,
  0x1B5, 0x2208, 0x2105, 0x221E, 0x29DD, 0x131, 0x222B, 0x22BA, 0x2124, 0x22BA, 0x2A17,
  0x2A3C, 0x451, 0x12F, 0x1D55A, 0x3B9, 0x2A3C, 0x20000BF, 0x1D4BE, 0x2208, 0x22F9,
  0x22F5, 0x22F4, 0x22F3, 0x2208, 0x2062, 0x129, 0x456, 0x20000EF, 0x135, 0x439,
  0x1D527, 0x237, 0x1D55B, 0x1D4BF, 0x458, 0x454, 0x3BA, 0x3F0, 0x137, 0x43A, 0x1D528,
  0x138, 0x445, 0x45C, 0x1D55C, 0x1D4C0, 0x21DA, 0x21D0, 0x291B, 0x290E, 0x2266,
  0x2A8B, 0x2962, 0x13A, 0x29B4, 0x2112, 0x3BB, 0x27E8, 0x2991, 0x27E8, 0x2A85, 0x20000AB,
  0x2190, 0x21E4, 0x291F, 0x291D, 0x21A9, 0x21AB, 0x2939, 0x2973, 0x21A2, 0x2AAB,
  0x2919, 0x2AAD, 0x1002AAD, 0x290C, 0x2772, 0x7B, 0x5B, 0x298B, 0x298F, 0x298D,
  0x13E, 0x13C, 0x2308, 0x7B, 0x43B, 0x2936, 0x201C, 0x201E, 0x2967, 0x294B, 0x21B2,
  0x2264, 0x2190, 0x21A2, 0x21BD, 0x21BC, 0x21C7, 0x2194, 0x21C6, 0x21CB, 0x21AD,
  0x22CB, 0x22DA, 0x2264, 0x2266, 0x2A7D, 0x2A7D, 0x2AA8, 0x2A7F, 0x2A81, 0x2A83,
  0x10022DA, 0x2A93, 0x2A85, 0x22D6, 0x22DA, 0x2A8B, 0x2276, 0x2272, 0x297C, 0x230A,
  0x1D529, 0x2276, 0x2A91, 0x21BD, 0x21BC, 0x296A, 0x2584, 0x459, 0x226A, 0x21C7,
  0x231E, 0x296B, 0x25FA, 0x140, 0x23B0, 0x23B0, 0x2268, 0x2A89, 0x2A89, 0x2A87,
  0x2A87, 0x2268, 0x22E6, 0x27EC, 0x21FD, 0x27E6, 0x27F5, 0x27F7, 0x27FC, 0x27F6,
  0x21AB, 0x21AC, 0x2985, 0x1D55D, 0x2A2D, 0x2A34, 0x2217, 0x5F, 0x25CA, 0x25CA,
  0x29EB, 0x28, 0x2993, 0x21C6, 0x231F, 0x21CB, 0x296D, 0x200E, 0x22BF, 0x2039, 0x1D4C1,
  0x21B0, 0x2272, 0x2A8D, 0x2A8F, 0x5B, 0x2018, 0x201A, 0x142, 0x200003C, 0x2AA6,
  0x2A79, 0x22D6, 0x22CB, 0x22C9, 0x2976, 0x2A7B, 0x2996, 0x25C3, 0x22B4, 0x25C2,
  0x294A, 0x2966, 0x1002268, 0x1002268, 0x223A, 0x20000AF, 0x2642, 0x2720, 0x2720,
  0x21A6, 0x21A6, 0x21A7, 0x21A4, 0x21A5, 0x25AE, 0x2A29, 0x43C, 0x2014, 0x2221,
  0x1D52A, 0x2127, 0x20000B5, 0x2223, 0x2A, 0x2AF0, 0x20000B7, 0x2212, 0x229F, 0x2238,
  0x2A2A, 0x2ADB, 0x2026, 0x2213, 0x22A7, 0x1D55E, 0x2213, 0x1D4C2, 0x223E, 0x3BC,
  0x22B8, 0x22B8, 0x8022D9, 0xC0226B, 0x80226B, 0x21CD, 0x21CE, 0x8022D8, 0xC0226A,
  0x80226A, 0x21CF, 0x22AF, 0x22AE, 0x2207, 0x144, 0xC02220, 0x2249, 0x802A70, 0x80224B,
  0x149, 0x2249, 0x266E, 0x266E, 0x2115, 0x20000A0, 0x80224E, 0x80224F, 0x2A43, 0x148,
  0x146, 0x2247, 0x802A6D, 0x2A42, 0x43D, 0x2013, 0x2260, 0x21D7, 0x2924, 0x2197,
  0x2197, 0x802250, 0x2262, 0x2928, 0x802242, 0x2204, 0x2204, 0x1D52B, 0x802267,
  0x2271, 0x2271, 0x802267, 0x802A7E, 0x802A7E, 0x2275, 0x226F, 0x226F, 0x21CE, 0x21AE,
  0x2AF2, 0x220B, 0x22FC, 0x22FA, 0x220B, 0x45A, 0x21CD, 0x802266, 0x219A, 0x2025,
  0x2270, 0x219A, 0x21AE, 0x2270, 0x802266, 0x802A7D, 0x802A7D, 0x226E, 0x2274, 0x226E,
  0x22EA, 0x22EC, 0x2224, 0x1D55F, 0x20000AC, 0x2209, 0x8022F9, 0x8022F5, 0x2209,
  0x22F7, 0x22F6, 0x220C, 0x220C, 0x22FE, 0x22FD, 0x2226, 0x2226, 0xE02AFD, 0x802202,
  0x2A14, 0x2280, 0x22E0, 0x802AAF, 0x2280, 0x802AAF, 0x21CF, 0x219B, 0x802933, 0x80219D,
  0x219B, 0x22EB, 0x22ED, 0x2281, 0x22E1, 0x802AB0, 0x1D4C3, 0x2224, 0x2226, 0x2241,
  0x2244, 0x2244, 0x2224, 0x2226, 0x22E2, 0x22E3, 0x2284, 0x802AC5, 0x2288, 0xC02282,
  0x2288, 0x802AC5, 0x2281, 0x802AB0, 0x2285, 0x802AC6, 0x2289, 0xC02283, 0x2289,
  0x802AC6, 0x2279, 0x20000F1, 0x2278, 0x22EA, 0x22EC, 0x22EB, 0x22ED, 0x3BD, 0x23,
  0x2116, 0x2007, 0x22AD, 0x2904, 0xC0224D, 0x22AC, 0xC02265, 0xC0003E, 0x29DE, 0x2902,
  0xC02264, 0xC0003C, 0xC022B4, 0x2903, 0xC022B5, 0xC0223C, 0x21D6, 0x2923, 0x2196,
  0x2196, 0x2927, 0x24C8, 0x20000F3, 0x229B, 0x229A, 0x20000F4, 0x43E, 0x229D, 0x151,
  0x2A38, 0x2299, 0x29BC, 0x153, 0x29BF, 0x1D52C, 0x2DB, 0x20000F2, 0x29C1, 0x29B5,
  0x3A9, 0x222E, 0x21BA, 0x29BE, 0x29BB, 0x203E, 0x29C0, 0x14D, 0x3C9, 0x3BF, 0x29B6,
  0x2296, 0x1D560, 0x29B7, 0x29B9, 0x2295, 0x2228, 0x21BB, 0x2A5D, 0x2134, 0x2134,
  0x20000AA, 0x20000BA, 0x22B6, 0x2A56, 0x2A57, 0x2A5B, 0x2134, 0x20000F8, 0x2298,
  0x20000F5, 0x2297, 0x2A36, 0x20000F6, 0x233D, 0x2225, 0x20000B6, 0x2225, 0x2AF3,
  0x2AFD, 0x2202, 0x43F, 0x25, 0x2E, 0x2030, 0x22A5, 0x2031, 0x1D52D, 0x3C6, 0x3D5,
  0x2133, 0x260E, 0x3C0, 0x22D4, 0x3D6, 0x210F, 0x210E, 0x210F, 0x2B, 0x2A23, 0x229E,
  0x2A22, 0x2214, 0x2A25, 0x2A72, 0x20000B1, 0x2A26, 0x2A27, 0xB1, 0x2A15, 0x1D561,
  0x20000A3, 0x227A, 0x2AB3, 0x2AB7, 0x227C, 0x2AAF, 0x227A, 0x2AB7, 0x227C, 0x2AAF,
  0x2AB9, 0x2AB5, 0x22E8, 0x227E, 0x2032, 0x2119, 0x2AB5, 0x2AB9, 0x22E8, 0x220F,
  0x232E, 0x2312, 0x2313, 0x221D, 0x221D, 0x227E, 0x22B0, 0x1D4C5, 0x3C8, 0x2008,
  0x1D52E, 0x2A0C, 0x1D562, 0x2057, 0x1D4C6, 0x210D, 0x2A16, 0x3F, 0x225F, 0x2000022,
  0x21DB, 0x21D2, 0x291C, 0x290F, 0x2964, 0x40223D, 0x155, 0x221A, 0x29B3, 0x27E9,
  0x2992, 0x29A5, 0x27E9, 0x20000BB, 0x2192, 0x2975, 0x21E5, 0x2920, 0x2933, 0x291E,
  0x21AA, 0x21AC, 0x2945, 0x2974, 0x21A3, 0x219D, 0x291A, 0x2236, 0x211A, 0x290D,
  0x2773, 0x7D, 0x5D, 0x298C, 0x298E, 0x2990, 0x159, 0x157, 0x2309, 0x7D, 0x440,
  0x2937, 0x2969, 0x201D, 0x201D, 0x21B3, 0x211C, 0x211B, 0x211C, 0x211D, 0x25AD,
  0x20000AE, 0x297D, 0x230B, 0x1D52F, 0x21C1, 0x21C0, 0x296C, 0x3C1, 0x3F1, 0x2192,
  0x21A3, 0x21C1, 0x21C0, 0x21C4, 0x21CC, 0x21C9, 0x219D, 0x22CC, 0x2DA, 0x2253,
  0x21C4, 0x21CC, 0x200F, 0x23B1, 0x23B1, 0x2AEE, 0x27ED, 0x21FE, 0x27E7, 0x2986,
  0x1D563, 0x2A2E, 0x2A35, 0x29, 0x2994, 0x2A12, 0x21C9, 0x203A, 0x1D4C7, 0x21B1,
  0x5D, 0x2019, 0x2019, 0x22CC, 0x22CA, 0x25B9, 0x22B5, 0x25B8, 0x29CE, 0x2968, 0x211E,
  0x15B, 0x201A, 0x227B, 0x2AB4, 0x2AB8, 0x161, 0x227D, 0x2AB0, 0x15F, 0x15D, 0x2AB6,
  0x2ABA, 0x22E9, 0x2A13, 0x227F, 0x441, 0x22C5, 0x22A1, 0x2A66, 0x21D8, 0x2925,
  0x2198, 0x2198, 0x20000A7, 0x3B, 0x2929, 0x2216, 0x2216, 0x2736, 0x1D530, 0x2322,
  0x266F, 0x449, 0x448, 0x2223, 0x2225, 0x20000AD, 0x3C3, 0x3C2, 0x3C2, 0x223C, 0x2A6A,
  0x2243, 0x2243, 0x2A9E, 0x2AA0, 0x2A9D, 0x2A9F, 0x2246, 0x2A24, 0x2972, 0x2190,
  0x2216, 0x2A33, 0x29E4, 0x2223, 0x2323, 0x2AAA, 0x2AAC, 0x1002AAC, 0x44C, 0x2F,
  0x29C4, 0x233F, 0x1D564, 0x2660, 0x2660, 0x2225, 0x2293, 0x1002293, 0x2294, 0x1002294,
  0x228F, 0x2291, 0x228F, 0x2291, 0x2290, 0x2292, 0x2290, 0x2292, 0x25A1, 0x25A1,
  0x25AA, 0x25AA, 0x2192, 0x1D4C8, 0x2216, 0x2323, 0x22C6, 0x2606, 0x2605, 0x3F5,
  0x3D5, 0xAF, 0x2282, 0x2AC5, 0x2ABD, 0x2286, 0x2AC3, 0x2AC1, 0x2ACB, 0x228A, 0x2ABF,
  0x2979, 0x2282, 0x2286, 0x2AC5, 0x228A, 0x2ACB, 0x2AC7, 0x2AD5, 0x2AD3, 0x227B,
  0x2AB8, 0x227D, 0x2AB0, 0x2ABA, 0x2AB6, 0x22E9, 0x227F, 0x2211, 0x266A, 0x2283,
  0x20000B9, 0x20000B2, 0x20000B3, 0x2AC6, 0x2ABE, 0x2AD8, 0x2287, 0x2AC4, 0x27C9,
  0x2AD7, 0x297B, 0x2AC2, 0x2ACC, 0x228B, 0x2AC0, 0x2283, 0x2287, 0x2AC6, 0x228B,
  0x2ACC, 0x2AC8, 0x2AD4, 0x2AD6, 0x21D9, 0x2926, 0x2199, 0x2199, 0x292A, 0x20000DF,
  0x2316, 0x3C4, 0x23B4, 0x165, 0x163, 0x442, 0x20DB, 0x2315, 0x1D531, 0x2234, 0x2234,
  0x3B8, 0x3D1, 0x3D1, 0x2248, 0x223C, 0x2009, 0x2248, 0x223C, 0x20000FE, 0x2DC,
  0x20000D7, 0x22A0, 0x2A31, 0x2A30, 0x222D, 0x2928, 0x22A4, 0x2336, 0x2AF1, 0x1D565,
  0x2ADA, 0x2929, 0x2034, 0x2122, 0x25B5, 0x25BF, 0x25C3, 0x22B4, 0x225C, 0x25B9,
  0x22B5, 0x25EC, 0x225C, 0x2A3A, 0x2A39, 0x29CD, 0x2A3B, 0x23E2, 0x1D4C9, 0x446,
  0x45B, 0x167, 0x226C, 0x219E, 0x21A0, 0x21D1, 0x2963, 0x20000FA, 0x2191, 0x45E,
  0x16D, 0x20000FB, 0x443, 0x21C5, 0x171, 0x296E, 0x297E, 0x1D532, 0x20000F9, 0x21BF,
  0x21BE, 0x2580, 0x231C, 0x231C, 0x230F, 0x25F8, 0x16B, 0x20000A8, 0x173, 0x1D566,
  0x2191, 0x2195, 0x21BF, 0x21BE, 0x228E, 0x3C5, 0x3D2, 0x3C5, 0x21C8, 0x231D, 0x231D,
  0x230E, 0x16F, 0x25F9, 0x1D4CA, 0x22F0, 0x169, 0x25B5, 0x25B4, 0x21C8, 0x20000FC,
  0x29A7, 0x21D5, 0x2AE8, 0x2AE9, 0x22A8, 0x299C, 0x3F5, 0x3F0, 0x2205, 0x3D5, 0x3D6,
  0x221D, 0x2195, 0x3F1, 0x3C2, 0x100228A, 0x1002ACB, 0x100228B, 0x1002ACC, 0x3D1,
  0x22B2, 0x22B3, 0x432, 0x22A2, 0x2228, 0x22BB, 0x225A, 0x22EE, 0x7C, 0x7C, 0x1D533,
  0x22B2, 0xC02282, 0xC02283, 0x1D567, 0x221D, 0x22B3, 0x1D4CB, 0x1002ACB, 0x100228A,
  0x1002ACC, 0x100228B, 0x299A, 0x175, 0x2A5F, 0x2227, 0x2259, 0x2118, 0x1D534, 0x1D568,
  0x2118, 0x2240, 0x2240, 0x1D4CC, 0x22C2, 0x25EF, 0x22C3, 0x25BD, 0x1D535, 0x27FA,
  0x27F7, 0x3BE, 0x27F8, 0x27F5, 0x27FC, 0x22FB, 0x2A00, 0x1D569, 0x2A01, 0x2A02,
  0x27F9, 0x27F6, 0x1D4CD, 0x2A06, 0x2A04, 0x25B3, 0x22C1, 0x22C0, 0x20000FD, 0x44F,
  0x177, 0x44B, 0x20000A5, 0x1D536, 0x457, 0x1D56A, 0x1D4CE, 0x44E, 0x20000FF, 0x17A,
  0x17E, 0x437, 0x17C, 0x2128, 0x3B6, 0x1D537, 0x436, 0x21DD, 0x1D56B, 0x1D4CF, 0x200D,
  0x200C,
]
