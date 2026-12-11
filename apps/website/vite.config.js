import { defineConfig } from 'vite';
import { fileURLToPath } from 'node:url';
import fs from 'node:fs';
import path from 'node:path';

const here = path.dirname(fileURLToPath(import.meta.url));
const page = (name) => path.resolve(here, name);

// The home page has an optional hardware demo video in public/media/. This plugin publishes
// media/manifest.json ({ video, poster }) saying which files exist, in dev (computed per request) and in the
// build, so the page can degrade to a placeholder without ever requesting a missing file.
const mediaDir = path.resolve(here, 'public/media');
const mediaManifest = () => ({
  video: fs.existsSync(path.join(mediaDir, 'hardware-demo.mp4')),
  poster: fs.existsSync(path.join(mediaDir, 'hardware-demo-poster.jpg')),
});
const fgMediaManifest = () => ({
  name: 'fg-media-manifest',
  configureServer(server) {
    server.middlewares.use((req, res, next) => {
      if (req.url && req.url.split('?')[0].endsWith('/media/manifest.json')) {
        res.setHeader('Content-Type', 'application/json');
        res.setHeader('Cache-Control', 'no-store');
        res.end(JSON.stringify(mediaManifest()));
        return;
      }
      next();
    });
  },
  generateBundle() {
    this.emitFile({ type: 'asset', fileName: 'media/manifest.json', source: JSON.stringify(mediaManifest()) });
  },
});

export default defineConfig({
  base: './',
  plugins: [fgMediaManifest()],
  server: {
    port: 5174,
    // allow importing ../../shared/i18n/*.json in dev
    fs: { allow: [path.resolve(here, '../..')] },
  },
  preview: { port: 5174 },
  build: {
    target: 'es2020',
    cssCodeSplit: false,
    rollupOptions: {
      // multi-page site: every HTML file is an entry
      input: {
        index: page('index.html'),
        'how-it-works': page('how-it-works.html'),
        research: page('research.html'),
        business: page('business.html'),
        pricing: page('pricing.html'),
        roadmap: page('roadmap.html'),
        team: page('team.html'),
      },
    },
  },
});
