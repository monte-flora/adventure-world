MAKING THE REALM'S ART WITH GEMINI
==================================

The ground is a few seamless textures (grass, road, water ...). Everything that stands on it (trees,
houses, lampposts, the campfire ...) is a "prop": one picture each, placed in the level files.
Until you make a picture, the game uses a grey-and-stripes placeholder for it.

THE EASY WAY (Mac): pixi run gemini-next
------------------------------------------
1. In the terminal, in the game folder, run:   pixi run gemini-next
   It copies the next picture's words and opens Gemini in your browser.
2. In Gemini: paste (Cmd+V) and send.
3. Like the picture? Download it. That's it: the helper grabs it from Downloads, puts it in in/,
   turns it into game art, and copies the next one. Not great? Ask Gemini for another one first.
   Press n to skip a picture, q to stop. Start a new Gemini chat for each picture.
   - pixi run gemini-next --list   shows which pictures are done and which are missing
   - pixi run gemini-next oak      makes (or redoes) just the oak
   - pixi run gemini-next --redo dirt_road "no stripes, even all over"
                                   puts a picture on the redo list with what to fix. The next
                                   pixi run gemini-next does the redos first (the fix goes into the
                                   words it copies), then the missing ones. Done redos drop off the
                                   list (it lives in redo.txt; you can edit it by hand).
   - --downloads DIR               if your browser saves somewhere other than ~/Downloads
   It only opens the Gemini page. It never clicks, reads or logs in to anything.

NO WEBSITE (Mac): pixi run gemini-next --local
-----------------------------------------------
A picture model on this Mac (mflux, FLUX.2 klein; about 40 s a picture) paints from the same words and
the same to-do list (redos first, then missing), and the same import runs. No Gemini, no keys.
   - pixi run gemini-next --local               everything on the list (leave it running)
   - pixi run gemini-next --local --count 20    the first 20
   - pixi run gemini-next --local oak           just the oak, again (also: --set characters, --seed 12)
Look at local_sheet.jpg here afterwards: every picture it made that run. A picture it replaced is kept
in rejected/<name>_was_<date>; in/<name>.local.txt has the words and the seed (a remake takes the next
seed, so it differs). Not good? --redo NAME "what to fix", then --local again. Hero rows (hero_*) are
left for Gemini unless you name one: the local model does not keep him the same from frame to frame.

THE BY-HAND WAY
---------------
1. Pick a prompt in prompts/ (ground_*.txt are the ground textures, the rest are props).
2. Open Gemini. Paste ALL of STYLE.txt, then the whole prompt file, and send it.
3. Like it? Download the picture and save it in the in/ folder, named after the prompt file:
       prompts/oak.txt          ->  in/oak.png
       prompts/ground_grass.txt ->  in/ground_grass.png
   (.png, .jpg or .webp all work.) Not great? Ask Gemini for another one: "again, but darker leaves".
4. In the terminal, in the game folder, run:
       pixi run import-art
   It cuts out the magenta background, shrinks the picture to the game's pixel size, makes ground
   textures tile with no seams, and writes shadowfall/realm/props/<name>.png + <name>.json
   (or shadowfall/realm/ground/<name>.png).
5. Play (pixi run shadowfall) or open the prop editor (pixi run realm-editor) to see it.

Tips
- Props must be ALONE on flat magenta (#FF00FF). If the cut-out has pink edges, ask Gemini for a
  "flatter, pure magenta background".
- assets.json says how big each prop is in the game and which part of it you bump into ("foot").
- A prop's .json in realm/props/ can be tweaked by hand (foot, anchor, lights, front). Put
  "keep": true in it and the next import keeps your changes.
- Never paste passwords or keys anywhere. Gemini only ever gets these prompts.
