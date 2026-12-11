# FootGuard SoleSense product demo video

58 s, 1920x1080, 30 fps. Music and sound effects, no voiceover. A single HTML composition (`comp.html`), every value a
pure function of time, rendered frame by frame with the onetake pipeline (PolyForm Noncommercial, student project use).

Scenes: drop-in insole swap (0 s), pressure switch (9.5 s), pressure and temperature sites (18 s), vibration sense check
(26 s), patient, family and doctor (35 s), survey totals (46 s). The survey figures are counts from our Google Form
(14 responses); the response sheet holds contact details and is not in the repository.

## Files
- `comp.html` the whole film (vector shoe cutaway, callouts, phone and dashboard mocks)
- `motion.js` onetake move library (copy of `onetake/lib/motion.js`)
- `onetake/` onetake render scripts. `render.py`, `stills.py` and `probe.py` were patched to launch the installed
  Chrome (`channel='chrome'`) because Playwright's bundled Chromium would not start on this machine.
- `fonts/` Anton, Geist, Geist Mono (all OFL)
- `work/shot.py` dump full-size stills: `python work/shot.py 5.0,20.8,46.6` writes `work/f_<t>.png`

## Re-render
Needs Python with `playwright numpy Pillow soundfile`, Google Chrome, ffmpeg.

```
cd video/hardware-demo
python onetake/scripts/render.py comp.html --out work/final_raw.mp4 --samples 5 --shutter 130 --crf 20
cd audio && python make_score.py && cd ..
ffmpeg -y -i audio/music.wav -i audio/sfx.wav -filter_complex "[0:a]volume=0.8[m];[m][1:a]amix=inputs=2:normalize=0,loudnorm=I=-16:TP=-1.5" -ar 48000 audio/mix.wav
ffmpeg -y -i work/final_raw.mp4 -i audio/mix.wav -c:v libx264 -preset slow -crf 23 -pix_fmt yuv420p -r 30 -c:a aac -b:a 160k -shortest \
  -movflags +faststart ../../apps/website/public/media/hardware-demo.mp4
ffmpeg -y -ss 7.5 -i work/final_raw.mp4 -frames:v 1 -q:v 2 ../../apps/website/public/media/hardware-demo-poster.jpg
```

## Editing
Scene windows are in `SCENES` and `CHAPS`, motion in `seek()`; sound cues in `audio/make_score.py` use the same times.
Phone and dashboard values are simulated. The vibration check and pressure switch are design features, not yet built in
the firmware.
