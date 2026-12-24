import { copyFile, mkdir, rm } from 'node:fs/promises'
import { dirname } from 'node:path'
import { build } from 'esbuild'

// Only these public resources are allowed into the desktop bundle.
const resources = [
  'index.html', 'favicon.svg', 'laptop.svg', 'meadow.svg',
  'fonts/manrope.woff2', 'fonts/OFL.txt',
  'examples/design.webp', 'examples/music.webp',
  'examples/window.jpg', 'examples/outdoors.jpg', 'examples/credits.txt'
]
const windows = process.argv.includes('--windows')
const out = windows ? 'build/windows-www' : 'build/www'
await rm(out, { recursive: true, force: true })
for (const file of resources) {
  const dest = out + '/' + file
  await mkdir(dirname(dest), { recursive: true })
  await copyFile('web/public/' + file, dest)
}

await build({
  entryPoints: ['web/src/main.tsx'],
  bundle: true,
  format: 'iife',
  platform: 'browser',
  jsx: 'automatic',
  outfile: out + '/peek.js',
  minify: true,
  define: { PEEK_WINDOWS: JSON.stringify(windows), 'process.env.NODE_ENV': '"production"' },
  external: ['/fonts/*', '/*.svg'],
  legalComments: 'external',
  target: ['safari16', 'chrome110']
})
