const {base} = document.documentElement.dataset
// Only the decorative crowd rotates. Agent portraits use the original atlas.
const pageSeed = crypto.getRandomValues(new Uint32Array(1))[0]
let loading, render

async function generate() {
  const [module, response] = await Promise.all([
    import('./elf-atlas.js'),
    fetch(base+'/elf.glsl',{credentials:'omit', redirect:'error'})
  ])
  if (!response.ok) throw Error('Shader unavailable')
  const source = await response.text()
  render = seed => module.renderElfAtlas(source,seed)
  return render(pageSeed)
}

function load() {
  return loading ||= generate().then(atlas=>{
    document.documentElement.dataset.renderer='noisemaker'
    return atlas
  }).catch(()=>{
    // The board and onboarding still work when the browser blocks graphics.
    document.documentElement.dataset.renderer='unavailable'
    return null
  })
}

function draw(canvas, atlas, idx, size) {
  if (!atlas) return
  const tile=atlas.width/16
  canvas.width=canvas.height=size
  const context=canvas.getContext('2d')
  context.drawImage(atlas,idx%16*tile,(8-Math.floor(idx/16))*tile,tile,tile,0,0,size,size)
}

export function portrait(canvas,idx) {
  load().then(atlas=>{
    if (canvas.isConnected) draw(canvas,atlas,idx,80)
  })
}

const badge = document.querySelector('.brand canvas')
if (badge) load().then(atlas=>{
  if (!atlas) return
  draw(badge,atlas,128,128)
  badge.toBlob(blob=>{
    if (blob) document.querySelector('link[rel=icon]').href=URL.createObjectURL(blob)
  })
})

function rotateElves(stage, first) {
  const reduced = matchMedia('(prefers-reduced-motion: reduce)')
  const visible = new Set()
  let timer, previous, busy = false
  let atlas = first, next = 129

  function active() {
    return atlas && !document.hidden && !reduced.matches && visible.size && !stage.closest('[hidden],[inert]')
  }
  function schedule() {
    clearTimeout(timer)
    if (!busy && active()) timer = setTimeout(replace, 1900 + Math.random()*2400)
  }
  async function replace() {
    if (!active()) return
    busy = true
    try {
      // Use the spare cells first. Generate another batch only when needed.
      if (next === 144) {
        atlas = await render(crypto.getRandomValues(new Uint32Array(1))[0])
        next = 0
      }
      if (!active()) return
      const choices = [...visible].filter(elf => elf !== previous)
      if (!choices.length) return
      const elf = choices[Math.floor(Math.random()*choices.length)]
      const out = elf.animate([{opacity:1,scale:1},{opacity:0,scale:.68}],
        {duration:145,easing:'ease-in',fill:'forwards'})
      await out.finished
      out.cancel()
      if (!active() || !visible.has(elf)) return
      draw(elf,atlas,next++,128)
      if (next === 128) next++ // Skip the brand portrait.
      previous = elf
      await elf.animate([{opacity:0,scale:.68},{opacity:1,scale:1.06,offset:.7},{opacity:1,scale:1}],
        {duration:270,easing:'ease-out'}).finished
    } catch {
      // A lost graphics context should leave the current crowd in place.
      atlas = null
    } finally {
      busy = false
      schedule()
    }
  }
  const observer = new IntersectionObserver(entries=>{
    for (const entry of entries) {
      if (entry.intersectionRatio >= .3) visible.add(entry.target)
      else visible.delete(entry.target)
    }
    schedule()
  },{threshold:.3})
  for (const elf of stage.children) observer.observe(elf)
  document.addEventListener('visibilitychange',schedule)
  reduced.addEventListener('change',schedule)
  new MutationObserver(schedule).observe(document.getElementById('page'),{attributes:true,attributeFilter:['inert']})
}

export async function assemble() {
  const stage = document.getElementById('horde')
  if (stage.childElementCount) return
  const atlas = await load()
  if (!atlas || stage.childElementCount) return
  let seed = pageSeed % 2147483646 + 1, id = 0
  const random = () => ((seed = seed * 16807 % 2147483647) / 2147483647)
  const crowd = document.createDocumentFragment()
  // Pair rows at the same pitch, with the back faces between the front hats.
  // Leave more vertical space where the crowd changes scale.
  const rows = [
    // count, pitch divisor, first center, size, elevation, rise at the edges
    [30, 30,   .5,  1.29, 81,   34],
    [29, 30,    1,  1.31, 71,   30],
    [22, 22,    .5, 1.26, 58,   26],
    [21, 22,     1, 1.30, 47,   21],
    [13, 13.14, .82, 1.16, 27,   14],
    [13, 13.14, .32, 1.29, 10.5,  8]
  ]
  rows.forEach(([count,columns,start,scale,height,rise]) => {
    const step = 100 / columns
    const width = step * scale
    for (let n=0; n<count; n++) {
      const elf = document.createElement('canvas')
      const x = (n + start + (random()-.5)*.07) * step
      const edge = Math.abs(2*x/100 - 1)
      const lift = height + edge**2 * rise + (random()-.5) * 2.4
      const idx = (id++ * 71 + 37) % 128
      const tilt = (random()-.5)*13 + (50-x)*.085
      draw(elf,atlas,idx,128)
      elf.dataset.sprite = idx
      elf.style.left = x+'%'
      elf.style.bottom = lift+'%'
      // On wider layouts, cap each hat by row height so faces stay visible.
      const size = width*(.96+random()*.08)
      elf.style.width = size+'%'
      elf.style.width = `min(${size}%, ${size*4.17}cqh)`
      elf.style.setProperty('--angle', tilt+'deg')
      crowd.append(elf)
    }
  })
  stage.append(crowd)
  rotateElves(stage,atlas)
}
