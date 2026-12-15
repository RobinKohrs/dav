// Testhilfe: baut daten.json + daten.bin wie im VERTRAG (Abschnitt 1) aus einfachen JS-Arrays
// und lädt sie mit dem echten datenLaden() aus inst/dav_tabelle.
const PAKET = new URL('../../inst/dav_tabelle/', import.meta.url).href

export async function module () {
  return { daten: await import(PAKET + 'daten.js'), suche: await import(PAKET + 'suche.js') }
}

// So viele Nachkommastellen braucht der genaueste Wert (wie B in R), 7 = mehr als 6
export function dezimalen (werte) {
  let max = 0
  for (const v of werte) {
    if (v === null || !Number.isFinite(v)) continue
    const t = String(Number(v.toPrecision(15)))
    let d = 0
    const e = t.indexOf('e')
    const mantisse = e >= 0 ? t.slice(0, e) : t
    const punkt = mantisse.indexOf('.')
    if (punkt >= 0) d = mantisse.length - punkt - 1
    if (e >= 0) d = Math.max(0, d - Number(t.slice(e + 1)))
    if (d > max) max = d
    if (max >= 7) return 7
  }
  return max
}

// spec: [{ name, typ, werte, tz?, geordnet?, stufen? }]; werte: Strings/null, Zahlen/null/NaN, true/false/null
export function binaer (spec, extra = {}) {
  const n = spec[0].werte.length
  const teile = []
  let pos = 0
  const spalten = spec.map(s => {
    const k = { name: s.name, typ: s.typ, klasse: s.klasse ?? s.typ }
    let roh
    if (s.typ === 'text' || s.typ === 'faktor') {
      const stufen = s.stufen ?? [...new Set(s.werte.filter(v => v !== null))]
      const nr = new Map(stufen.map((x, i) => [x, i]))
      roh = new Int32Array(n)
      for (let i = 0; i < n; i++) roh[i] = s.werte[i] === null ? -1 : nr.get(s.werte[i])
      k.stufen = stufen
      if (s.typ === 'faktor') k.geordnet = !!s.geordnet
      k.puffer = { start: pos, n, art: 'i32' }
    } else if (s.typ === 'logisch') {
      roh = new Int8Array(n)
      for (let i = 0; i < n; i++) roh[i] = s.werte[i] === null ? -1 : (s.werte[i] ? 1 : 0)
      k.puffer = { start: pos, n, art: 'i8' }
    } else {
      roh = new Float64Array(n)
      const nan = []
      for (let i = 0; i < n; i++) {
        const v = s.werte[i]
        roh[i] = v === null ? NaN : v
        if (typeof v === 'number' && Number.isNaN(v)) nan.push(i)
      }
      k.puffer = { start: pos, n, art: 'f64' }
      k.nan = nan
      if (s.typ === 'zeit') k.tz = s.tz ?? 'UTC'
      if (s.typ === 'zahl') {
        const endlich = s.werte.filter(v => v !== null && Number.isFinite(v))
        k.ganzzahl = s.ganzzahl ?? endlich.every(v => v === Math.round(v))
        k.einheit = s.einheit ?? null
        k.dezimalen = s.dezimalen ?? dezimalen(s.werte)
      }
    }
    const bytes = new Uint8Array(roh.buffer)
    teile.push(bytes)
    pos += bytes.length
    const rest = (8 - pos % 8) % 8
    if (rest) { teile.push(new Uint8Array(rest)); pos += rest }
    return k
  })
  const puffer = new Uint8Array(pos)
  let o = 0
  for (const t of teile) { puffer.set(t, o); o += t.length }
  const kopf = { titel: 't', objekt: 't', n, zeilennamen: false, hinweise: [], ki: { an: false, grund: 'aus' }, bytes: pos, spalten, ...extra }
  return { kopf, puffer: puffer.buffer }
}

// Altes Format (für den Code in vorher/)
export async function laden (spec, extra = {}) {
  const m = await module()
  const { kopf, puffer } = binaer(spec, extra)
  // Wie im Browser ohne ?blatt= in der Adresse
  globalThis.location ??= { search: '' }
  globalThis.fetch = async datei => datei === 'daten.json'
    ? { ok: true, json: async () => structuredClone(kopf) }
    : { ok: true, arrayBuffer: async () => puffer.slice(0) }
  return { ...m, d: await m.daten.datenLaden() }
}

export function alleZeilen (n) {
  const a = new Int32Array(n)
  for (let i = 0; i < n; i++) a[i] = i
  return a
}

// Zufall mit Startwert, damit Messungen vergleichbar bleiben
export function zufall (start = 1) {
  let a = start >>> 0
  const u = () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
  u.norm = () => Math.sqrt(-2 * Math.log(u() || 1e-12)) * Math.cos(2 * Math.PI * u())
  u.int = (a, b) => a + Math.floor(u() * (b - a + 1))
  u.wahl = liste => liste[Math.floor(u() * liste.length)]
  return u
}
