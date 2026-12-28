# Shirin V22 — original Godot source for porting

This is a **source handoff**, not a playable release. The current main branch is deliberately untouched. V22 was based on a separate city/relief implementation, so copying its main.gd over current main would remove newer features.

The original saved archive is Qirol-Shahar-V22.zip (parts .001 and .002). Combine the two parts byte-for-byte and extract; its Godot project is complete and has the original Shirin-V14.glb and textures. Obtain the archive from the project owner. This branch does not include the large model or game assets.

Start at scripts/main.gd (Shirin node build in the main game), scripts/relief.gd (_build_shirin_link, road_level, terrain collision), scripts/ring_traffic.gd (crossroads), shirin/district.gd (district model, geometry/collision), scripts/minimap.gd (route and S marker), and tools/link22.gd (road continuity test). Original V22 city map and route are approximate, not surveyed GPS data. Port carefully to current godot/ without overwriting later code.
