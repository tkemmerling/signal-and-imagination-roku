// Requires scripts/install-tools.ps1
// Project the poster into a 5 x 3 multi-angle texture for the Roku's 2D renderer.
const fs = require('node:fs')
const path = require('node:path')
const jpeg = require('../.local/node_modules/jpeg-js')
const crypto = require('node:crypto')
const local = path.resolve(__dirname, '../.local')
const cache = path.join(local, 'owned')
const out = path.join(cache, 'flow-v2')
const sha = data => crypto.createHash('sha256').update(data).digest('hex')
function read(file) {
    if (fs.realpathSync(file) !== file) throw Error('Linked input refused')
    return fs.readFileSync(file)
}
const { spawnSync } = require('node:child_process')
const validation = spawnSync('python', ['-I', '-B', '-S', path.join(__dirname, 'config_validation.py'), '--mode'],
  { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] })
if (validation.error) {
    console.error('Python 3.12 is required to validate configuration.')
    process.exit(1)
}
if (validation.status !== 0) process.exit(1)
if (validation.stdout.trim() !== 'owned') {
    console.error('Select owned mode before rendering.')
    process.exit(1)
}
const input = read(path.join(cache,'index.json'))
const index = JSON.parse(input.toString().replace(/^\uFEFF/, ''))
const titles = Object.values(index.titles)
if (index.source !== 'owned' || !titles.length) throw Error('Expected an owned artwork manifest')
function approved(t) {
    if (typeof t.poster !== "string" || t.allowTransform !== true || !/^[a-zA-Z0-9_-]+\.jpg$/.test(t.poster))
        throw Error('Each poster needs a plain filename and explicit transformation rights')
    const data = read(path.join(cache, 'images', t.poster))
    if (sha(data) !== t.sha256) throw Error('Artwork differs from approved SHA-256')
    return data
}
// Validate the entire batch before writing the first texture.
titles.forEach(approved)
if (fs.existsSync(out) && fs.realpathSync(out) !== out) throw Error('Linked output refused')
fs.mkdirSync(out, {recursive:true})
const W = 176, H = 264, R = 56
const bg = [9,15,25]
function render(src) {
    const width = 5*W, height = 3*(H+R)
    const data = Buffer.alloc(width*height*4)
    for (let band=0; band<3; band++) for (let col=0; col<width; col++) {
        const view = band*5 + Math.floor(col/W) - 7
        const u = (col%W + .5)/W
        // The outer edge is closer. The inside edge recedes toward the center.
        const turn = Math.abs(view)/7
        const depth = view < 0 ? u : 1-u
        const scale = 1 - .245*turn*depth
        const x = (view<0 ? u*(1-.245*turn)/scale : u/scale)*src.width
        const top = H*(1-scale)/2, base = H-top
        const light = 1 + turn*(-.02 - .36*depth + (depth < .012 ? .20 : 0))
        for (let row=0; row<H+R; row++) {
            const dy = row+.5-base
            const reflection = dy>=0
            const distance = reflection ? dy-4 : -dy
            const y = (1-distance/(H*scale))*src.height
            const offset = ((band*(H+R)+row)*width+col)*4
            data[offset+3]=255
            if (distance<0 || y<0 || y>=src.height || (reflection && distance>=R-4)) {
                for(let c=0;c<3;c++) data[offset+c]=bg[c]
                continue
            }
            const intensity = reflection ? .62*Math.pow(1-distance/(R-4),1.6) : 1
            const sx = Math.min(src.width-2, Math.max(0,Math.floor(x-.5)))
            const sy = Math.min(src.height-2, Math.max(0,Math.floor(y-.5)))
            const p = 4*(sy*src.width+sx), q = p+4*src.width
            for(let c=0;c<3;c++){
                const avg = (src.data[p+c]+src.data[p+4+c]+src.data[q+c]+src.data[q+4+c])/4
                data[offset+c]=Math.min(255, Math.round(bg[c]*(1-intensity)+avg*light*intensity))
            }
        }
    }
    return jpeg.encode({width,height,data},85).data
}
const textures = Object.create(null)
for (const t of titles) {
    if (textures[t.sha256]) continue
    const source = jpeg.decode(approved(t), {useTArray:true})
    const data = render(source)
    const hash = sha(data)
    const file = path.join(out, hash + '.jpg')
    if (!fs.existsSync(file)) fs.writeFileSync(file, data, {flag:'wx'})
    if (sha(read(file)) !== hash) throw Error('Texture checksum mismatch')
    textures[t.sha256] = hash
}
const receipt = path.join(cache, 'render.json')
if (fs.existsSync(receipt)) read(receipt)
fs.writeFileSync(receipt, JSON.stringify({manifest:sha(input),textures}))
console.log(Object.keys(textures).length, 'authorized textures ready')
