# Sarajevo map data

The streamed map uses WGS 84 / UTM zone 34N (EPSG:32634). One Godot unit is one meter. The local origin is at 43.8582° N, 18.4295° E with a vertical datum offset of 500 m. Negative Z is grid north. The 24 by 18 array of 1,024 m tiles covers approximately 24.6 × 18.4 km including the urban area and surrounding hills.

## OpenStreetMap

© OpenStreetMap contributors. The vector source is the Geofabrik Bosnia and Herzegovina extract. The derived geographic data uses the Open Data Commons Open Database License (ODbL).

- https://www.openstreetmap.org/copyright
- https://opendatacommons.org/licenses/odbl/1-0/
- https://download.geofabrik.de/europe/bosnia-herzegovina.html

## Elevation

Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

- https://doi.org/10.5270/ESA-c5d3d65

## Where the game uses estimates

Road centerlines and building outlines follow mapped features. Building height and floor counts use OpenStreetMap tags where present. Otherwise the game estimates height from footprint and use. Roof forms and facade materials are procedural, with mapped tags and historic designations informing material choices. The named points are mapped landmarks, with procedural building geometry.

Road lanes and sidewalks use mapped widths and sidewalk tags where available, with defaults by road class elsewhere. Bridge decks, curbs, and walkway clearances are gameplay geometry. The terrain is derived from the approximately 30 m Copernicus surface model and smoothed for walking. It cannot resolve individual steps or precise street grades. Woodland and park polygons contain procedurally placed trees in addition to individually mapped trees. The earlier TerraPrinter scene is still available as a reference.

The custom Sebilj model uses the fountain’s [mapped footprint](https://www.openstreetmap.org/way/224360068) and a visual reference from [Sarajevo’s tourism guide](https://www.sarajevonavigator.ba/en/places/sebilj-480). The game model uses the fountain’s arched timber screens, carved eaves, patinated roof and paired drinking basins. Its weathered timber, stone and metal share the project’s photographic material tiles.

## Retro art and river detail

The 64 and 128 pixel textures were painted for this project. Visual references include [Grand Theft Auto: Vice City](https://www.rockstargames.com/games/vicecity), [Grand Theft Auto: San Andreas](https://www.rockstargames.com/games/sanandreas), and [Mafia (2002)](https://store.steampowered.com/app/40990/Mafia/).

The Vijećnica model uses its OpenStreetMap footprint and the City Hall's renovation documentation for its striped masonry, arched windows, cornices, and towers. The Old Town models use mapped footprints with modeled domes, minarets, steeples, shopfronts, and door trims. The game models are exterior approximations. [Vijećnica renovation](https://vijecnica.ba/en/reconstruction/renovation-details) · [Visit Sarajevo](https://www.visitsarajevo.ba/sarajevo-in-ottoman-empire/)

Water surfaces and flow direction follow OpenStreetMap riverbank and centerline geometry for the Miljacka and the Bosna, including Mala Bosna. Game depth, current speeds and water levels are estimated from the elevation surface and tuned for walking and swimming. The Roman Bridge deck follows its OpenStreetMap footprint. [Roman Bridge footprint](https://www.openstreetmap.org/way/1115515654) · [Ilidža bridge reference](https://www.visitsarajevo.ba/ilidza/?lang=en)

## Setting and surface art

The game presents a fictional Sarajevo built on present-day OpenStreetMap geography. Its streets bring together Ottoman-era residences, Austro-Hungarian civic architecture, contemporary trams, and stadiums. Original game artwork emphasizes limewash, timber, brick, carved stone, and cobbled courts.

Ground material regions use mapped land-use and sports polygons together with an authored old-town surface zone. The old-town texture zone is an art choice and does not describe surveyed Ottoman-era land use.

## Street and landmark details

The house eaves, timber bay windows and limewashed façades take cues from Svrzo’s House. Street furniture and paint color are art placement choices on the mapped city footprint. [Museum of Sarajevo, Svrzo’s House](https://www.muzejsarajeva.ba/en/Depandansi/svrzina-kuca/)

Vijećnica’s riverfront galleries, arches, medallions and cornices are exterior approximations based on the restoration notes and façade photography. Brusa Bezistan’s roof uses six main domes plus two small ones. The design keeps the requested later landmarks alongside Ottoman-era residences and markets. [Vijećnica restoration](https://vijecnica.ba/en/reconstruction/renovation-details) · [World Monuments Fund photographs](https://www.wmf.org/monuments/sarajevo-city-hall) · [Museum of Sarajevo, Brusa Bezistan](https://www.muzejsarajeva.ba/en/Depandansi/brusa-bezistan/)

## Tram and final central-city detailing

Line 3 follows both directions of the mapped contemporary Baščaršija–Ilidža alignment. The game uses the route as a scenic loop for an original wooden carriage design. Weathered enamel, period materials, and district-specific stop furniture tie the original tram design into the rest of the city. [GRAS Line 3](https://gras.ba/sektori/) · [OpenStreetMap outbound](https://www.openstreetmap.org/relation/2171296) · [OpenStreetMap return](https://www.openstreetmap.org/relation/3285669)

Large mapped blocks use four façade treatments with plinths, stringcourses and varied window spacing. Four central tiles carry new physical balcony slabs, roof cornices and street canopies. The ledges are scene geometry intended for a future climbing system.

The Koševo trackside kiosk and shelters are original game scenery placed outside the OpenStreetMap running track footprint. The south entrance of Park Jezero–Betanija has original shelters and trail furniture inspired by the municipality’s park improvements. [OpenStreetMap running track](https://www.openstreetmap.org/relation/8788942) · [Općina Centar park works](https://centar.ba/vijesti/19077/izvodjenje-radova-na-uredjenju-gradskog-parka-jezero-betanija)

The white nišani in Kovači, Alifakovac, and Stadion use original low-poly profiles. Plot rows are representative, with terrain heights sampled from the game meshes and setbacks from paths, buildings, and tree trunks. [Kovači memorial](https://www.mcsarajevo.ba/mezarja-i-spomenici) · [Alifakovac heritage inventory](https://zpr.ks.gov.ba/sites/default/files/2024-11/ZPR_Licna_karta_kantona_EN.pdf#page=42) · [Stadion cemetery, Općina Centar](https://www.centar.ba/vijesti/21796/delegacije-polozile-cvijece-na-sehidska-mezarja-i-spomen-obiljezja)

Cemetery fences follow representative sections of the mapped perimeters. Openings are left where those perimeters meet existing paths and roads, and the fence heights follow the in-game terrain.

Street lighting uses 24 placed OpenStreetMap street-lamp points from the project extract. The remaining 2,492 fixture positions are inferred along streets tagged as lit, with setbacks and heights sampled from the game meshes. [OpenStreetMap lamp tagging](https://wiki.openstreetmap.org/wiki/Tag:highway%3Dstreet_lamp)

The nighttime house markers use 80 walkable approaches sampled from modeled doors, with fictional interiors and loot. An audit of 193 eligible modeled door panels found a median height of 2.20 m and median width of 1.32 m. The player capsule is 1.78 m high, and the new interior ceiling and door heights are 2.72 m and 2.10 m. Existing building footprints retain their meter scale and heights continue to use mapped values where available. [Traditional residential plans at Svrzo’s House](https://hrcak.srce.hr/en/file/219925#page=2)

## Landmark façades

The Presidency Building and National Theatre use their mapped exterior footprints and hand-modeled street façades. Their heights and architectural proportions are visual estimates. The Presidency uses rusticated stonework, warm upper walls, arched sash windows and a bracketed cornice. The theatre uses a pale exterior, loggia columns and a balustrade. Sacred Heart Cathedral’s south façade uses twin copper spires, stained glass and modeled rose-window tracery. The stone weathering, glazing and masonry relief are procedural. [Presidency Building photographs](https://commons.wikimedia.org/wiki/Category:Building_of_the_Presidency_of_Bosnia_and_Herzegovina) · [National Theatre restoration](https://nps.ba/novost/narodno-pozoriste-sarajevo-ce-zablistati-punim-sjajem/623) · [Vijećnica façade restoration](https://vijecnica.ba/en/reconstruction/renovation-details)

## Building character and material photographs

The rebuilt mosque exteriors refer to the contemporary appearances of Sarajevo's Gazi Husrev-begova, Baščaršijska, Careva, Ferhadija, Alipašina and Magribija mosques. Model details include Begova's fountain pavilion and five courtyard bays, Baščaršija's compact three-dome portico, Careva's white courtyard arcade, Alipašina's pale columns and tiled landing, and Magribija's tile roof and timber gallery. Local photographs were used as design references. Heights and unmeasured details are estimates. [Gazi Husrev-bey Library](https://ghb.ba/en/historijat/) · [Baščaršija Mosque](https://sarajevo.travel/en/things-to-do/bascarsija-mosque/489) · [Careva Mosque](https://starigrad.ba/predstavljamo-znamenitosti-i-kulturno-historijske-spomenike-u-starom-gradu-4/) · [Old Town mosques](https://www.visitsarajevo.ba/bs/bascarsija/) · [Alipašina photographs](https://radiosarajevo.ba/metromahala/teme/alipasina-dzamija/245481) · [Magribija photographs](https://stav.ba/vijest/magribija-dah-dobrine-sejhove/12710)

Svrzo's House uses white limewashed walls, deep timber eaves, low hipped roofs and a yard-facing gallery. Despić House uses colored plaster, pale pilasters, sash windows and arched ground-floor openings. The Markale market hall's triple entrance and the Academy of Fine Arts' copper dome and turrets anchor their respective streets. [Svrzo's House](https://www.muzejsarajeva.ba/en/Depandansi/svrzina-kuca/) · [Despić House](https://www.visitsarajevo.ba/listings/the-despica-house/) · [Markale and the Academy](https://www.visitsarajevo.ba/sarajevo-in-austro-hungarian-empire/?lang=en)

The twelve 512 px world material tiles were generated with the built-in image tool from two orthographic albedo-atlas prompts. The first requested aged lime plaster, Ottoman limestone ashlar, dark oak, faded buff stucco, terracotta roof tiles and worn granite setts. The second requested fine aggregate asphalt, weathered concrete, blue-green patinated copper, meadow grass, forest soil and aged red brick. Generated tiles were cropped and edge-blended for repetition across the modeled world.

## Landmark surroundings and façade finishes

Baščaršija Square uses stone setts and café furniture around Sebilj. Kazandžiluk's displays use the mapped pedestrian lane and original models of copper plates and džezvas. Street furniture locations are approximated to fit the modeled pedestrian widths. [Baščaršija Square](https://www.sarajevonavigator.ba/en/places/bascarsija-square-467) · [Kazandžiluk storefront photographs](https://visitbih.ba/en/one-of-the-oldest-streets-of-sarajevo-kazandziluk-500-years-long-tradition/)

The riverfront includes Inat kuća's white plaster, projecting timber windows and tiled roof, terrace furniture, and warm lighting on Vijećnica. The Academy riverfront includes wood handrails and evening LEDs on the existing Festina Lente route. Trg fra Grge Martića includes a modeled approximation of the three-meter Ivan Pavao II monument at its mapped location. [House of Spite](https://www.sarajevonavigator.ba/en/places/house-of-spite-297) · [Vijećnica façade lighting](https://sarajevo.travel/en/text/new-facade-lighting-illuminates-vijecnica-city-hall/874) · [Festina Lente design](https://www.amilahrustic.com/work/festina-lente-bridge) · [Cathedral parvis photograph](https://www.photohound.co/spot/sacred-heart-cathedral-1000368)

The built-in image tool generated the `historic_surfaces.png` material atlas from a prompt for a neutral, orthographic six-cell sheet of sage limewash, dusty rose render, blue-gray stucco, rubble sandstone, exposed handmade brick, and worn limestone flagstones. The swatches were edge-blended for repeating use on plaster, masonry bases, and landmark paving.

The built-in image tool also generated the transparent [linden canopy sprite](civic/linden_tree.png) from a prompt for an isolated mature Sarajevo street linden with small olive leaf clusters, readable branches, and neutral diffuse light.

### Painted sprite artwork

The animal, vegetation, tool, inventory and shop-display atlases use original generated artwork. Prompts specified side-on tabby cat movement, ground and flight poses for rock pigeons, slender poplars and firs, low grasses and yellow lilies, and isolated hand-painted merchandise and equipment. The storefront art depicts copperwork, haberdashery and apothecary wares with period materials. The finished sheets were cropped and aligned to the game's frame and inventory grids.

The Republic flag and Tvrtko shield follow the project's existing emblem compositions with newly painted fabric and metal surfaces. The market prints use game renders of Sarajevo. Supporter tags retain the game's fictional club names, and the pharmacy sign uses typeset lettering and a drawn cross.

## Sarajevo 1984 heritage markers

The Koševo opening, Zetra ice events, and city memorial signs are original interpretive props for the game. Koševo hosted the opening on 8 February. Zetra hosted ice hockey, figure skating, and the closing ceremony. Venue and ceremony details follow the [Olympic Committee of Bosnia and Herzegovina](https://okbih.ba/en/news/42nd-anniversary-of-the-opening-of-the-1984-sarajevo-wog/2754), the [IOC account of the Zetra Olympic Complex](https://www.olympics.com/ioc/news/zetra-olympic-complex), and the [1984 organizing committee’s final report](https://digital.la84.org/digital/collection/p17103coll8/id/11863/). The Zetra approach uses the [local venue directory](https://www.navigator.ba/p/olimpijska-dvorana-zetra) and the center-city marker uses the memorial location in the existing OpenStreetMap export.

## Release presentation

The steel interface uses an original generated photograph of weathered metal. The street ambience uses original synthesized stereo loops. Real-world shops, religious sites, landmarks, and neighborhoods provide geographic context. The events, interior layouts, people, and activities are fictional gameplay.


## Painterly material and animal finish

The original trowelled limewash tile was generated for this project as a flat albedo swatch. Facades combine it with the existing plaster colors so the wall materials retain their local paint and window patterns. The stone, timber and paving passes use procedural mineral, fibre and aggregate variation. Svrzo’s House guided the relationship between pale plaster and dark timber, and Vijećnica’s restoration notes distinguish its colored plaster courses from ashlar. [Cultural Heritage of the Islamic World, Svrzo’s House](https://www.islamicarchitecturalheritage.com/listings/svrzos-house) · [Vijećnica restoration](https://vijecnica.ba/en/reconstruction/renovation-details)

The animal finish uses the existing game-authored animation atlases. A game shader adds locally masked tuxedo and silver saddle coat markings, refines the tabby coats, and picks out the rock pigeon's dark wing bars and iridescent plumage. [UC Davis Veterinary Genetics Laboratory, agouti coats](https://vgl.vetmed.ucdavis.edu/test/agouti-cat) · [Cornell Lab, Rock Pigeon identification](https://www.allaboutbirds.org/guide/Rock_Pigeon/id)


## Landmark interiors and 2.5D sprites

Landmark entrances use the mapped exteriors. All ten interiors, artifact designs, and their placement are fictional game content. The rooms use original fixtures and the city’s stone, plaster, and timber materials to echo each building’s exterior. The guard sprite and patrol routes were created for the game.

The existing animal atlases and wind-animated plant cards render as pixel-stepped 2D textures in the lit 3D city. Texture filtering takes over at distance to reduce shimmer. The presentation draws on Square Enix and Acquire’s discussion of combining lit sprites and 3D environments. [Octopath Traveler II developer interview](https://www.unrealengine.com/developer-interviews/octopath-traveler-ii-builds-a-bigger-bolder-world-in-its-stunning-hd-2d-style)

## Game engine

Built with Godot Engine 4.6 under the MIT license. The engine copyright, license, and links to its bundled third-party notices are available on the [Godot Engine license page](https://godotengine.org/license/).

The backpack fabric swatch was generated for the game as a macro canvas photograph. The original pedestrian atlas and animation layout remain in use, with the canvas finish limited to the relevant backpack and shoulder-bag pixels.
