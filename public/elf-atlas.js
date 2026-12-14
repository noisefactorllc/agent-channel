// Noisemaker 1.5.46 stable WebGL2 core. See noisemaker-LICENSE.txt.
// https://shaders.noisedeck.app/1.5.46/noisemaker-shaders-core.esm.min.js
// SHA-256 736c18a0a75e38116c762ff7696a00c31642eea3dec67796d89bc16978ed481a
import { CanvasRenderer, unregisterEffect } from './noisemaker-shaders-core.esm.min.js'

let sequence = 0

// Reuse the resulting canvas to crop every elf. The shader writes premultiplied
// RGBA and receives the atlas dimensions in the standard vec2 resolution.
export async function renderElfAtlas(glsl, seed, tileSize = 128) {
  const version = '#version 300 es'
  if (!glsl.startsWith(version)) throw Error('Invalid atlas shader')
  glsl = glsl.replace(version, version+'\n#define COHORT_SEED '+(seed >>> 0)+'u')
  const source = document.createElement('canvas')
  const width = source.width = tileSize * 16
  const height = source.height = tileSize * 9
  const renderer = new CanvasRenderer({
    canvas: source, width, height, preferWebGPU: false,
    onError(error) { throw error }
  })
  // Portable effects register globally. Keep concurrent renders independent.
  const func = 'workerElvesAtlas' + ++sequence
  let registered = false
  try {
    await renderer.registerPortableEffect({
      namespace: 'user', func, starter: true,
      passes: [{ program: 'atlas', outputs: { fragColor: 'outputTex' } }],
      shaders: { atlas: { glsl } }
    })
    registered = true
    const pipeline = await renderer.compile(`search user\n${func}().write(o0)\nrender(o0)`)
    if (!pipeline) throw new Error('Atlas compilation interrupted')
    renderer.render(0)

    const atlas = document.createElement('canvas')
    atlas.width = width
    atlas.height = height
    atlas.getContext('2d').drawImage(source, 0, 0)
    return atlas
  } finally {
    if (registered) {
      unregisterEffect('user.' + func)
      unregisterEffect('user/' + func)
    }
    await renderer.dispose({ loseContext: true })
  }
}
