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

The custom Sebilj model uses the fountain’s [mapped footprint](https://www.openstreetmap.org/way/224360068) and a visual reference from [Sarajevo’s tourism guide](https://www.sarajevonavigator.ba/en/places/sebilj-480). Its details are modeled for the game.

## Retro art and river detail

The 64 and 128 pixel textures were painted for this project. Visual references include [Grand Theft Auto: Vice City](https://www.rockstargames.com/games/vicecity), [Grand Theft Auto: San Andreas](https://www.rockstargames.com/games/sanandreas), and [Mafia (2002)](https://store.steampowered.com/app/40990/Mafia/).

The Vijećnica model uses its OpenStreetMap footprint and the City Hall's renovation documentation for its striped masonry, arched windows, cornices, and towers. The Old Town models use mapped footprints with modeled domes, minarets, steeples, shopfronts, and door trims. The game models are exterior approximations. [Vijećnica renovation](https://vijecnica.ba/en/reconstruction/renovation-details) · [Visit Sarajevo](https://www.visitsarajevo.ba/sarajevo-in-ottoman-empire/)

Water surfaces and flow direction follow OpenStreetMap riverbank and centerline geometry for the Miljacka and the Bosna, including Mala Bosna. Game depth, current speeds and water levels are estimated from the elevation surface and tuned for walking and swimming. The Roman Bridge deck follows its OpenStreetMap footprint. [Roman Bridge footprint](https://www.openstreetmap.org/way/1115515654) · [Ilidža bridge reference](https://www.visitsarajevo.ba/ilidza/?lang=en)

## Setting and surface art

The game’s setting is the Ottoman era. The materials emphasize limewash, timber, brick, carved stone, and cobbled courts. The existing mapped stadiums are retained as requested and receive stadium masonry, cladding, grass, and field markings. The present-day OpenStreetMap footprints and road network remain the geographic basis for the current build.

Ground material regions use mapped land-use and sports polygons together with an authored old-town surface zone. The old-town texture zone is an art choice and does not describe surveyed Ottoman-era land use.

## Street and landmark details

The house eaves, timber bay windows and limewashed façades take cues from Svrzo’s House. Street furniture and paint color are art placement choices on the mapped city footprint. [Museum of Sarajevo, Svrzo’s House](https://www.muzejsarajeva.ba/en/Depandansi/svrzina-kuca/)

Vijećnica’s riverfront galleries, arches, medallions and cornices are exterior approximations based on the restoration notes and façade photography. Brusa Bezistan’s roof uses six main domes plus two small ones. The design keeps the requested later landmarks alongside Ottoman-era residences and markets. [Vijećnica restoration](https://vijecnica.ba/en/reconstruction/renovation-details) · [World Monuments Fund photographs](https://www.wmf.org/monuments/sarajevo-city-hall) · [Museum of Sarajevo, Brusa Bezistan](https://www.muzejsarajeva.ba/en/Depandansi/brusa-bezistan/)

## Tram and final central-city detailing

Line 3 follows both directions of the mapped contemporary Baščaršija–Ilidža alignment. The game uses the route as a scenic loop for an original wooden carriage design. It is a deliberate blend with the Ottoman-era art direction. [GRAS Line 3](https://gras.ba/sektori/) · [OpenStreetMap outbound](https://www.openstreetmap.org/relation/2171296) · [OpenStreetMap return](https://www.openstreetmap.org/relation/3285669)

Large mapped blocks use four façade treatments with plinths, stringcourses and varied window spacing. Four central tiles carry new physical balcony slabs, roof cornices and street canopies. The ledges are scene geometry intended for a future climbing system.

The Koševo trackside kiosk and shelters are original game scenery placed outside the OpenStreetMap running track footprint. The south entrance of Park Jezero–Betanija has original shelters and trail furniture inspired by the municipality’s park improvements. [OpenStreetMap running track](https://www.openstreetmap.org/relation/8788942) · [Općina Centar park works](https://centar.ba/vijesti/19077/izvodjenje-radova-na-uredjenju-gradskog-parka-jezero-betanija)

The white nišani in Kovači, Alifakovac, and Stadion use original low-poly profiles. Plot rows are representative, with terrain heights sampled from the game meshes and setbacks from paths, buildings, and tree trunks. [Kovači memorial](https://www.mcsarajevo.ba/mezarja-i-spomenici) · [Alifakovac heritage inventory](https://zpr.ks.gov.ba/sites/default/files/2024-11/ZPR_Licna_karta_kantona_EN.pdf#page=42) · [Stadion cemetery, Općina Centar](https://www.centar.ba/vijesti/21796/delegacije-polozile-cvijece-na-sehidska-mezarja-i-spomen-obiljezja)

Cemetery fences follow representative sections of the mapped perimeters. Openings are left where those perimeters meet existing paths and roads, and the fence heights follow the in-game terrain.

Street lighting uses 24 placed OpenStreetMap street-lamp points from the project extract. The remaining 2,492 fixture positions are inferred along streets tagged as lit, with setbacks and heights sampled from the game meshes. [OpenStreetMap lamp tagging](https://wiki.openstreetmap.org/wiki/Tag:highway%3Dstreet_lamp)

The nighttime house markers use 80 walkable approaches sampled from modeled doors, with fictional interiors and loot. An audit of 193 eligible modeled door panels found a median height of 2.20 m and median width of 1.32 m. The player capsule is 1.78 m high, and the new interior ceiling and door heights are 2.72 m and 2.10 m. Existing building footprints retain their meter scale and heights continue to use mapped values where available. [Traditional residential plans at Svrzo’s House](https://hrcak.srce.hr/en/file/219925#page=2)
