# Generate the Sarajevo district meshes

The checked-in GLBs are ready to import in Godot. To regenerate them from the original GIS working data, install NumPy, Shapely 2, rasterio, pyproj, osmium, and mapbox-earcut, then run:

```sh
python3 tools/generated-city/build.py /path/to/gis-work /path/to/staging-city
```

The GIS work directory contains the Copernicus DEM, the cached OSM features (or the OSM PBF), the river routes, the Ottoman zone definitions, and the previous district tree placements. See the [data sources](../../city/DATA_SOURCES.md) for provenance. Copy the regenerated GLBs from the staging directory into `city/districts`. The live `city/districts.json` includes the curated landmark data.

Generate the optional neighborhood overlays from the same source data with:

```sh
python3 tools/generated-city/build.py /path/to/gis-work /path/to/staging-city --neighborhoods-only
```

Copy the staged `neighborhoods/` and `neighborhoods.json` into `city/`. Public spaces follow OpenStreetMap land-use footprints. Small private yards are inferred beside mapped houses, with setbacks from roads, buildings, and water.

After installing rebuilt districts or neighborhood overlays, run `python3 tools/generated-city/clean_plants.py city` to remove generated vegetation from the finished paving. The minimap is rendered from the same map inputs using `create_minimap.py`.
