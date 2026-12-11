# FootGuard SoleSense hardware demo video

55.3 s, 1920x1080, 30 fps, silent. A single HTML composition (`comp.html`), every value a pure function of time,
rendered frame by frame with the onetake pipeline (PolyForm Noncommercial, student project use).

## Files
- `comp.html` the whole film (vector shoe cutaway, callouts, phone and dashboard mocks)
- `motion.js` onetake move library (copy of `onetake/lib/motion.js`)
- `onetake/` onetake render scripts. `render.py`, `stills.py` and `probe.py` were patched to launch the installed
  Chrome (`channel='chrome'`) because Playwright's bundled Chromium would not start on this machine.
- `fonts/` Anton, Geist, Geist Mono (all OFL)
- `work/shot.py` dump full-size stills: `python work/shot.py 5.0,20.8,46.6` writes `work/f_<t>.png`

## Re-render
Needs Python with `playwright numpy Pillow`, Google Chrome, ffmpeg.

```
cd video/hardware-demo
python onetake/scripts/render.py comp.html --out work/final_raw.mp4 --samples 10 --shutter 130 --crf 20
ffmpeg -y -i work/final_raw.mp4 -c:v libx264 -preset slow -crf 23 -pix_fmt yuv420p -r 30 -movflags +faststart -an \
  ../../apps/website/public/media/hardware-demo.mp4
ffmpeg -y -ss 43.6 -i work/final_raw.mp4 -frames:v 1 -q:v 2 ../../apps/website/public/media/hardware-demo-poster.jpg
```
Takes about 10 to 15 minutes on 8 cores.

## Editing
Copy and timings are in `CALL` (callout cards), `CAMS` (camera keys) and the integration block at the end of `seek()`.
Story time is held for 1.3 s after the explode (`HOLD0`, `HOLDN`) so the layer tags can be read.
Sensor sites follow `backend/app/sensors.py` `SITE_POSITIONS`. Phone and dashboard values are labelled "Example data".

## Sound (added after the picture)

The picture is untouched; sound is mixed on top of `work/hardware-demo-silent.mp4`.

- Narration: `audio_request.json` → Kokoro (local) via the media-use audio engine → `assets/voice/n01..n11.wav`.
  Needs `pip install kokoro-onnx soundfile` and `HYPERFRAMES_PYTHON` pointing at that Python.
- Music bed + UI sound effects: `python audio/make_score.py` → `audio/music.wav`, `audio/sfx.wav` (synthesised, no licences needed).
- Mix: narration placed at 0.5, 6.2, 11.6, 15.6, 20.6, 24.4, 27.6, 31.6, 40.0, 43.2, 50.8 s; music ducked under the voice; loudness -16 LUFS; video stream copied.
