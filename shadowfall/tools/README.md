# shadowfall/tools

Scripts for running, testing and exporting the Godot build (`run_tests.sh`, `export_web.sh`, owned by B0).
B7 (the kid's editor and the cave robot) adds its scripts here; `editor.py` and `cave_solver.py` stay in the repo root.
`polish.py` (+ `polish_import.gd`): the editor's Polish button: the cave map and prompt for Gemini, and the
import that makes `levels/polish/<cave>/painted.webp` (cave size, < 1 MB, shipped as is in the web build).
`import_art.sh` (`pixi run import-art`, + `art_import.gd`, `import_art.gd`): the realm's Gemini art
(`realm/gemini/README.txt`): props keyed off magenta into `realm/props/<name>.png` + `.json`, ground
textures made seamless into `realm/ground/<name>.png`. `make_placeholders.py` draws the striped stand-ins
in `realm/gemini/placeholder/`; `pixi run import-art --placeholders` imports those where `in/` has nothing.

`import_characters.sh` (`pixi run import-characters`, + `char_import.gd`, `import_characters.gd`): the characters'
Gemini pictures (`art/gemini/README.txt`, `pixi run gemini-next --set characters`) into portraits, dialogue faces
(`art/ui/faces/`), villager sheets (`art/sheets/people_<look>.png`, same layout) and the map hero (`hero_<anim>` -> one row
in `art/sheets/candidates/`, then the live `art/sheets/hero_top.png` rebuilt; rows with no picture keep their
frames; `pixi run import-hero` does only those); `hero_compare.gd` (`pixi run hero-compare`) puts the drawn
hero next to the Gemini one, row by row.
What it writes is listed in `art/gemini/painted.json`, which `ArtCheck` lets use any colour.
`foes_local.py` (`pixi run foes-local`): the Shadow King (painted from his portrait) and the 18 monsters in the painted
style, made on this Mac (mflux): one picture per pose in `art/gemini/foes/`, frames made in code into
`art/sheets/candidates/foes/` (both git-ignored; same layout and size, the .json untouched), `install` backs the
drawn sheet up to `~/local-art-test/foes_backup/` and lists the new one in `art/gemini/painted.json`.
