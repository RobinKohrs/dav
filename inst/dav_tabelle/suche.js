// Suche: Eingabe zerlegen, Zeilen bewerten, Treffer markieren.
// Genau heißt: der Begriff steht so im Wert. Unscharf: Buchstabenfolge (stmk -> Steiermark) oder ein Tippfehler.

import { normalisieren, suchindex, spaltePasst, eintrag, maske, ziffernBedarf, ziffernPaare, woerterTeilen, wortzeichen } from './daten.js'

const GENAU = 100
// Punkte für eine Ziffer je nach Stelle (fehlt, mitten im Wort, nach Trennzeichen, am Anfang), zweite Hälfte: Text ist nur diese Ziffer
const EINE_ZIFFER = new Uint8Array([0, GENAU, GENAU + 15, GENAU + 25, 0, GENAU + 40, GENAU + 55, GENAU + 65])
const SPEICHER = 48e6 // Bytes für gemerkte Bewertungen über alle Spalten
const ZEICHEN = { '<': '<', '<=': '≤', '>': '>', '>=': '≥', '=': '=', '!=': '≠' }

// Eingabe zerlegen ----
// Ergebnis: { begriffe, text, hinweise }. hinweise sind fertige Sätze für die Filterleiste, leer, wenn alles verstanden wurde.

export function anfrageLesen (text, spalten, nurGenau = false) {
  const begriffe = []
  const hinweise = []
  const namen = spaltenNamen(spalten)

  for (const roh of mitLeerzeichen(zerlegen(text), namen)) {
    let teil = roh
    let ausschluss = false
    // Halb getippter Ausschluss: noch nichts filtern
    if (teil === '-' || teil === '-"') continue
    // -wort und -2023 schließen aus; eine negative Zahl sucht man mit "-1,5"
    if (teil.length > 1 && teil[0] === '-') { ausschluss = true; teil = teil.slice(1) }

    const vorne = spalteVorne(teil, namen)
    if (vorne?.spalte) {
      const { spalte, op, rest } = vorne
      // Halb getippt ("einwohner>", "bundesland:"): noch nichts filtern
      if (!rest) continue
      if (op === ':') {
        const wert = normalisieren(ohneAnfuehrung(rest))
        if (!wert) continue
        const art = rest.startsWith('"') || nurGenau || ausschluss ? 'phrase' : 'wort'
        begriffe.push({ art, wert, spalte: spalte.index, ausschluss, beschreibung: `„${ohneAnfuehrung(rest)}“ in ${spalte.name}` })
        continue
      }
      const v = vergleichBauen(spalte, op, ohneAnfuehrung(rest), roh)
      if (v.hinweis) hinweise.push(v.hinweis)
      begriffe.push({ ...v.begriff, ausschluss })
      continue
    }
    if (vorne?.mehrdeutig) {
      const liste = vorne.mehrdeutig.slice(0, 3).map(s => `„${s.name}“`).join(', ') + (vorne.mehrdeutig.length > 3 ? ' …' : '')
      hinweise.push(`„${roh}“: Spalte „${vorne.name}“ ist nicht eindeutig (${liste}).`)
      begriffe.push({ art: 'fehler', spalte: null, wert: roh, ausschluss })
      continue
    }
    // Unbekannte Spalte: wie bisher als Wort suchen (es könnte wörtlich so im Text stehen), aber sagen, warum
    if (vorne && /\p{L}/u.test(vorne.name)) {
      hinweise.push(`„${roh}“: Spalte „${vorne.name}“ gibt es nicht${vorne.op === ':' ? ', gesucht wird der ganze Text' : ''}.`)
    }

    const wert = normalisieren(ohneAnfuehrung(teil))
    if (!wert) continue
    // Ausschluss nur wörtlich: -wien wirft nicht auch „Wies“ weg
    const art = teil.startsWith('"') || nurGenau || ausschluss ? 'phrase' : 'wort'
    begriffe.push({ art, wert, spalte: null, ausschluss })
  }

  const ohne = spalten.filter(s => s.freieSuche === false)
  if (ohne.length && begriffe.some(b => b.spalte === null && (b.art === 'wort' || b.art === 'phrase') && /\d/.test(b.wert))) {
    const s = ohne[0]
    const welche = ohne.length === 1 ? `Spalte „${s.name}“` : `${ohne.length} Spalten (${ohne.slice(0, 3).map(x => `„${x.name}“`).join(', ')}${ohne.length > 3 ? ' …' : ''})`
    hinweise.push(`Zahlen in ${welche} sucht die freie Suche nicht durch, die Tabelle ist dafür zu groß. Gezielt geht es mit ${s.name}:123 oder ${s.name}>5.`)
  }
  return { begriffe, text, hinweise }
}

// An Leerzeichen trennen, Anführung hält zusammen. Nach einem Vergleich gehören „5 000“ und „2024-03-01 10:00“ zusammen.
function zerlegen (text) {
  const t = text
    .replace(/([<>=][+-]?\d{1,3})((?:\s\d{3})+)(?=[,.]\d|\s|$)/g, (_, a, b) => a + b.replace(/\s/g, ''))
    .replace(/([<>=](?:\d{4}-\d{1,2}-\d{1,2}|\d{1,2}\.\d{1,2}\.\d{4}))\s+(\d{1,2}:\d{2}(?::\d{2})?)(?=\s|$)/g, '$1T$2')
  return t.match(/(?:[^\s"]+|"[^"]*"?)+/g) ?? []
}

// Spaltennamen mit Leerzeichen gehen auch ohne Anführung: einwohner 2022>5000 wird zu einem Begriff,
// wenn es die Spalte „Einwohner 2022“ gibt; der ganze Name geht vor einer Spalte „2022“.
// Ein Minus gehört nur vorne dazu: -einwohner 2022>5000 schließt aus, einwohner -2022>5000 bleibt getrennt.
// Ein späteres Wort mit Minus nur, wenn der Name genau so heißt (bodentemperatur -10 cm>5).
function mitLeerzeichen (teile, namen) {
  if (!namen.mitLeerzeichen.length) return teile
  const raus = []
  for (let i = 0; i < teile.length; i++) {
    let genommen = 1
    const allein = teile[i] === '-' || teile[i] === '-"'
    for (let k = 2; !allein && k <= namen.woerter && i + k <= teile.length; k++) {
      const letzter = teile[i + k - 1]
      const m = letzter.match(/^([^<>=!:"]+?)(<=|>=|!=|<|>|=|:)/)
      if (!m || teile.slice(i, i + k - 1).some(t => /[<>=!:"]/.test(t))) continue
      const minus = teile.slice(i + 1, i + k).some(t => t[0] === '-')
      const name = [...teile.slice(i, i + k - 1), m[1]].join(' ').replace(/^-/, '')
      const n = normalisieren(name)
      if (namen.mitLeerzeichen.some(x => x.woertlich === n || (!minus && x.kompakt === kompakt(n)))) { genommen = k; break }
    }
    raus.push(teile.slice(i, i + genommen).join(' '))
    i += genommen - 1
  }
  return raus
}

function ohneAnfuehrung (t) {
  return t.replace(/^"/, '').replace(/"$/, '')
}

// Spaltennamen einmal je Tabelle aufbereiten
const namenGemerkt = new WeakMap()
function spaltenNamen (spalten) {
  let namen = namenGemerkt.get(spalten)
  if (!namen) {
    const liste = spalten.map(spalte => ({ spalte, norm: normalisieren(spalte.name.trim()), kompakt: kompakt(normalisieren(spalte.name)) }))
    // Namen mit Zeichen wie : oder > erkennt nur der genaue Vergleich am Anfang, längste zuerst
    const besondere = liste.filter(x => /[<>=!:"]/.test(x.spalte.name)).sort((a, b) => b.spalte.name.length - a.spalte.name.length)
    const mitLeerzeichen = liste.filter(x => /\s/.test(x.spalte.name.trim())).map(x => ({ ...x, woertlich: x.norm.replace(/\s+/g, ' ') }))
    // So viele Wörter darf ein Name ohne Anführung haben, höchstens 12; Pkw-Bestand 2023 tippt man auch als pkw bestand 2023
    const woerter = Math.min(12, mitLeerzeichen.reduce((m, x) => Math.max(m, wortzahl(x.spalte.name, /\s+/), wortzahl(x.spalte.name, /[\s_.-]+/)), 0))
    namen = { liste, besondere, mitLeerzeichen, woerter }
    namenGemerkt.set(spalten, namen)
  }
  return namen
}

// einwohner_2023, "Einwohner 2023" und einwohner2023 meinen dieselbe Spalte
function kompakt (n) {
  return n.replace(/[\s_.-]+/g, '')
}

function wortzahl (name, trenner) {
  return name.trim().split(trenner).filter(Boolean).length
}

// Spalte vorne im Begriff: { spalte, op, rest } oder { mehrdeutig: [...] } oder { name, op } ohne Spalte; null, wenn kein Operator
function spalteVorne (teil, namen) {
  let m = teil.match(/^"([^"]+)"(<=|>=|!=|<|>|=|:)(.*)$/)
  if (m) return { ...spalteFinden(m[1], namen), name: m[1], op: m[2], rest: m[3] }
  for (const { spalte, norm } of namen.besondere) {
    const laenge = spalte.name.length
    if (normalisieren(teil.slice(0, laenge)) !== norm) continue
    m = teil.slice(laenge).match(/^(<=|>=|!=|<|>|=|:)(.*)$/)
    if (m) return { spalte, name: spalte.name, op: m[1], rest: m[2] }
  }
  m = teil.match(/^([^<>=!:"]+?)(<=|>=|!=|<|>|=|:)(.*)$/)
  if (m) return { ...spalteFinden(m[1], namen), name: m[1], op: m[2], rest: m[3] }
  return null
}

// Genau, dann ohne Leer- und Trennzeichen, dann als eindeutiger Anfang
function spalteFinden (name, namen) {
  const n = normalisieren(name.trim())
  if (!n) return {}
  const genau = namen.liste.find(x => x.spalte.name === name)
  if (genau) return { spalte: genau.spalte }
  for (const feld of ['norm', 'kompakt']) {
    const k = feld === 'norm' ? n : kompakt(n)
    if (!k) return {}
    const gleich = namen.liste.filter(x => x[feld] === k)
    if (gleich.length === 1) return { spalte: gleich[0].spalte }
    if (gleich.length > 1) return { mehrdeutig: gleich.map(x => x.spalte) }
  }
  const anfang = namen.liste.filter(x => x.kompakt.startsWith(kompakt(n)))
  if (anfang.length === 1) return { spalte: anfang[0].spalte }
  if (anfang.length > 1) return { mehrdeutig: anfang.map(x => x.spalte) }
  return {}
}

// Vergleich auf einer Spalte. Getippte Werte liest die Spalte selbst (daten.js), Datum und Zeit als Bereich.
function vergleichBauen (spalte, op, text, roh) {
  const fehler = hinweis => ({ begriff: { art: 'fehler', spalte: spalte.index, wert: roh }, hinweis })

  if (spalte.typ === 'text' || spalte.typ === 'faktor') {
    if (op !== '=' && op !== '!=') return fehler(`„${roh}“: Text lässt sich nur mit = oder != vergleichen, Teile findet ${spalte.name}:wort.`)
    const wert = normalisieren(text)
    const begriff = { art: 'gleich', spalte: spalte.index, wert, negiert: op === '!=', beschreibung: `${spalte.name} ${ZEICHEN[op]} „${text}“` }
    if (!eintragGleich(suchindex(spalte), wert)) return { begriff, hinweis: `„${roh}“: „${text}“ kommt in „${spalte.name}“ nicht vor.` }
    return { begriff }
  }

  if (spalte.typ === 'logisch') {
    const t = normalisieren(text)
    const wahr = ['true', 't', 'wahr', 'ja', '1'].includes(t)
    const falsch = ['false', 'f', 'falsch', 'nein', '0'].includes(t)
    if ((op !== '=' && op !== '!=') || (!wahr && !falsch)) return fehler(`„${roh}“: Bei ${spalte.name} geht nur = oder != mit TRUE oder FALSE.`)
    const zahl = wahr ? 1 : 0
    return { begriff: { art: 'vergleich', spalte: spalte.index, op, von: zahl, bis: zahl, punkt: true, zahl, beschreibung: `${spalte.name} ${ZEICHEN[op]} ${wahr ? 'TRUE' : 'FALSE'}` } }
  }

  // Inf und -Inf wie in R: z < Inf, d = -Inf; verglichen wird der Wert selbst, nicht die Ortszeit
  if ((spalte.typ === 'datum' || spalte.typ === 'zeit') && /^[+-]?inf$/i.test(text.trim())) {
    const unendlich = text.trim()[0] === '-' ? -Infinity : Infinity
    const beschreibung = `${spalte.name} ${ZEICHEN[op]} ${unendlich > 0 ? 'Inf' : '-Inf'}`
    return { begriff: { art: 'vergleich', spalte: spalte.index, op, von: unendlich, bis: unendlich, punkt: true, zahl: unendlich, beschreibung } }
  }

  const b = spalte.lesen(text)
  if (!b) {
    if (spalte.typ === 'datum') return fehler(`„${roh}“: „${text}“ ist kein Datum (so geht es: 2023-03-13, 13.3.2023, 2023-03 oder 2023).`)
    if (spalte.typ === 'zeit') return fehler(`„${roh}“: „${text}“ ist keine Zeitangabe (so geht es: 2024-03-01 14:30 oder 2024-03-01).`)
    return fehler(`„${roh}“: „${text}“ ist keine Zahl (so geht es: 5000, 5.000 oder 3,5).`)
  }
  const beschreibung = vergleichText(spalte, op, b)
  if (spalte.typ === 'zeit') {
    // Mit Uhrzeit ordnen <, <=, >, >= nach dem Zeitpunkt wie in R; sonst zählt die Ortszeit, die in der Zelle steht
    if (b.uhrzeit && op !== '=' && op !== '!=') {
      const { sek, luecke } = b.zeitpunkt
      return { begriff: { art: 'vergleich', spalte: spalte.index, op, von: sek, bis: sek, punkt: true, luecke, zahl: sek, beschreibung } }
    }
    return { begriff: { art: 'vergleich', spalte: spalte.index, op, von: b.von, bis: b.bis, punkt: false, ortszeit: true, zahl: b.von, beschreibung } }
  }
  return { begriff: { art: 'vergleich', spalte: spalte.index, op, von: b.von, bis: b.bis, punkt: b.punkt, zahl: b.von, beschreibung } }
}

// So verstanden, wie es gefiltert wird: einwohner > 5 000, datum bis 2023-12-31, zeit ab 2024-03-01 00:00:00 (Europe/Vienna)
function vergleichText (spalte, op, b) {
  const name = spalte.name
  if (b.punkt) return `${name} ${ZEICHEN[op]} ${spalte.formatGenau(b.von)}`
  const f = spalte.format
  if (spalte.typ === 'datum') {
    const erster = f(b.von)
    const letzter = f(b.bis - 1)
    const tag = b.bis - b.von === 1
    switch (op) {
      case '<': return `${name} vor ${erster}`
      case '<=': return `${name} bis ${letzter}`
      case '>': return `${name} ab ${f(b.bis)}`
      case '>=': return `${name} ab ${erster}`
      case '=': return tag ? `${name} am ${erster}` : `${name} von ${erster} bis ${letzter}`
      default: return tag ? `${name} nicht am ${erster}` : `${name} nicht von ${erster} bis ${letzter}`
    }
  }
  const tz = spalte.zone ? ` (${spalte.zone})` : ''
  // Mit Uhrzeit ein Zeitpunkt wie in R; fällt er in die Lücke im Frühjahr, gilt ihr Ende
  if (b.uhrzeit && op !== '=' && op !== '!=') {
    const { sek, luecke } = b.zeitpunkt
    const wort = luecke ? { '<': 'vor', '<=': 'vor', '>': 'ab', '>=': 'ab' }[op] : { '<': 'vor', '<=': 'bis', '>': 'nach', '>=': 'ab' }[op]
    return `${name} ${wort} ${f(sek)}${tz}`
  }
  const o = spalte.formatOrtszeit
  switch (op) {
    case '<': return `${name} vor ${o(b.von)}${tz}`
    case '<=': return `${name} vor ${o(b.bis)}${tz}`
    case '>': return `${name} ab ${o(b.bis)}${tz}`
    case '>=': return `${name} ab ${o(b.von)}${tz}`
    case '=': return `${name} ab ${o(b.von)} und vor ${o(b.bis)}${tz}`
    default: return `${name} vor ${o(b.von)} oder ab ${o(b.bis)}${tz}`
  }
}

// Gibt es einen Eintrag, der genau so lautet?
function eintragGleich (index, wert) {
  const { alles, starts, anzahl } = index
  if (wert === '') {
    for (let c = 0; c < anzahl; c++) if (starts[c + 1] - 1 === starts[c]) return true
    return false
  }
  for (let i = alles.indexOf(wert); i >= 0; i = alles.indexOf(wert, i + 1)) {
    const anfang = i === 0 || alles.charCodeAt(i - 1) === 10
    const ende = i + wert.length === alles.length || alles.charCodeAt(i + wert.length) === 10
    if (anfang && ende) return true
  }
  return false
}

// Zeilen bewerten ----

// Begriff für Begriff: jeder grenzt die Zeilen weiter ein. Punkte ordnen die Treffer.
export function suchen (spalten, kandidaten, anfrage) {
  let zeilen = kandidaten
  let punkte = new Float32Array(zeilen.length)
  let mindestens = new Float32Array(zeilen.length).fill(Infinity)

  for (const begriff of anfrage.begriffe) {
    const p = begriffBewerten(begriff, spalten, zeilen)
    const neueZeilen = new Int32Array(zeilen.length)
    const neuePunkte = new Float32Array(zeilen.length)
    const neuesMindestens = new Float32Array(zeilen.length)
    let k = 0
    for (let i = 0; i < zeilen.length; i++) {
      const trifft = p[i] > 0
      if (trifft === begriff.ausschluss) continue
      neueZeilen[k] = zeilen[i]
      neuePunkte[k] = punkte[i] + (begriff.ausschluss ? 0 : p[i])
      neuesMindestens[k] = begriff.ausschluss ? mindestens[i] : Math.min(mindestens[i], p[i])
      k++
    }
    zeilen = neueZeilen.slice(0, k)
    punkte = neuePunkte.slice(0, k)
    mindestens = neuesMindestens.slice(0, k)
    if (k === 0) break
  }

  let genau = 0
  for (let i = 0; i < mindestens.length; i++) if (mindestens[i] >= GENAU) genau++
  return { zeilen, punkte, genau }
}

function begriffBewerten (begriff, spalten, zeilen) {
  const p = new Uint8Array(zeilen.length) // Punkte je Zeile, höchstens 165
  // Nicht verstandener Vergleich: trifft nichts, der Hinweis sagt warum
  if (begriff.art === 'fehler') return p

  if (begriff.art === 'vergleich') {
    const spalte = spalten[begriff.spalte]
    const werte = begriff.ortszeit ? spalte.ortszeiten() : spalte.werte
    const test = vergleicher(begriff)
    const logisch = spalte.typ === 'logisch'
    for (let i = 0; i < zeilen.length; i++) {
      const v = werte[zeilen[i]]
      if (logisch ? v >= 0 && test(v) : !Number.isNaN(v) && test(v)) p[i] = GENAU
    }
    return p
  }

  const auswahl = begriff.spalte === null ? spalten : [spalten[begriff.spalte]]
  for (const spalte of auswahl) {
    // Zahlen zeigt die Tabelle mit Komma, im Index stehen sie mit Punkt
    const q = spalte.typ === 'zahl' ? kommaZuPunkt(begriff.wert) : begriff.wert
    if (begriff.spalte === null && !spaltePasst(spalte, q)) continue
    const index = suchindex(spalte)
    if (begriff.art !== 'gleich' && !kannTreffen(index, begriff, q)) continue
    const b = bewertung(spalte, index, begriff, q, zeilen.length)
    const codes = index.codes
    if (b.einzeln) {
      for (let i = 0; i < zeilen.length; i++) {
        const c = codes ? codes[zeilen[i]] : zeilen[i]
        if (c < 0) continue
        const s = b.einzeln(c)
        if (s > p[i]) p[i] = s
      }
      continue
    }
    if (!b.treffer) continue
    const alle = b.alle
    const ganz = zeilen.length === spalte.n // alle Zeilen, also zeilen[i] === i
    if (ganz && codes) {
      for (let i = 0; i < codes.length; i++) {
        const c = codes[i]
        if (c >= 0 && alle[c] > p[i]) p[i] = alle[c]
      }
    } else if (ganz) {
      for (let i = 0; i < alle.length; i++) if (alle[i] > p[i]) p[i] = alle[i]
    } else if (codes) {
      for (let i = 0; i < zeilen.length; i++) {
        const c = codes[zeilen[i]]
        if (c >= 0 && alle[c] > p[i]) p[i] = alle[c]
      }
    } else {
      for (let i = 0; i < zeilen.length; i++) {
        const s = alle[zeilen[i]]
        if (s > p[i]) p[i] = s
      }
    }
  }
  return p
}

// Fehlt ein Zeichen des Begriffs in der ganzen Spalte, gibt es dort nichts (Tippfehler erlauben 1 oder 2 fehlende)
function kannTreffen (index, begriff, q) {
  const fehlt = bits(maske(q) & ~index.zeichen)
  if (fehlt === 0) return true
  const tippfehler = begriff.art === 'wort' && index.woerter !== null && q.length >= 4 && !/\d/.test(q)
  return tippfehler && fehlt <= (q.length >= 8 ? 2 : 1)
}

function kommaZuPunkt (q) {
  return q.replace(/(\d),(\d)/g, '$1.$2')
}

// Ein Datum ist ein Bereich [von, bis): <= heißt bis zum Ende, > heißt ab dem nächsten.
// Zahlen und Zeitpunkte sind Punkte; ein Zeitpunkt in der Lücke im Frühjahr steht für ihr Ende.
function vergleicher ({ op, von, bis, punkt, luecke }) {
  if (punkt) {
    switch (op) {
      case '<': return v => v < von
      case '<=': return luecke ? v => v < von : v => v <= von
      case '>': return luecke ? v => v >= von : v => v > von
      case '>=': return v => v >= von
      case '!=': return v => v !== von
      default: return v => v === von
    }
  }
  switch (op) {
    case '<': return v => v < von
    case '<=': return v => v < bis
    case '>': return v => v >= bis
    case '>=': return v => v >= von
    case '!=': return v => v < von || v >= bis
    default: return v => v >= von && v < bis
  }
}

// Gemerkte Bewertungen aller Spalten, die ältesten fliegen raus, wenn der Speicher voll ist
const gemerkt = new Map()
let gemerktBytes = 0

// Jeder verschiedene Eintrag wird nur einmal bewertet; bei wenigen Zeilen erst bei Bedarf
function bewertung (spalte, index, begriff, q, anzahlZeilen) {
  const nurWoertlich = begriff.art === 'phrase' || index.art !== 'text' || /\d/.test(q)
  const tippfehler = begriff.art === 'wort' && !nurWoertlich && index.woerter !== null
  const gleich = begriff.art === 'gleich'

  if (anzahlZeilen * 4 < index.anzahl) {
    const einzeln = new Map()
    return {
      einzeln: c => {
        let s = einzeln.get(c)
        if (s === undefined) {
          const t = eintrag(index, c)
          s = gleich ? ((t === q) !== begriff.negiert ? GENAU : 0) : punkte(t, q, nurWoertlich, tippfehler)
          einzeln.set(c, s)
        }
        return s
      }
    }
  }

  const schluessel = spalte.index + '\u0000' + begriff.art + '\u0000' + q + '\u0000' + (begriff.negiert ? 1 : 0)
  const alt = gemerkt.get(schluessel)
  if (alt && alt.index === index) {
    gemerkt.delete(schluessel)
    gemerkt.set(schluessel, alt)
    return alt
  }
  const neu = gleich ? gleichBewerten(index, q, begriff.negiert) : alleBewerten(index, q, nurWoertlich, tippfehler)
  neu.index = index
  gemerkt.set(schluessel, neu)
  gemerktBytes += neu.alle.byteLength
  while (gemerktBytes > SPEICHER && gemerkt.size > 1) {
    const aeltester = gemerkt.keys().next().value
    gemerktBytes -= gemerkt.get(aeltester).alle.byteLength
    gemerkt.delete(aeltester)
  }
  return neu
}

function gleichBewerten (index, q, negiert) {
  const { alles, starts, anzahl } = index
  const alle = new Uint8Array(anzahl).fill(negiert ? GENAU : 0)
  if (q === '') {
    for (let c = 0; c < anzahl; c++) if (starts[c + 1] - 1 === starts[c]) alle[c] = negiert ? 0 : GENAU
  } else {
    let e = 0
    for (let i = alles.indexOf(q); i >= 0; i = alles.indexOf(q, i + 1)) {
      while (starts[e + 1] <= i) e++
      if (i === starts[e] && starts[e + 1] - 1 - i === q.length) alle[e] = negiert ? 0 : GENAU
    }
  }
  let treffer = 0
  for (let c = 0; c < anzahl; c++) if (alle[c] > 0) treffer++
  return { alle, treffer }
}

// Alle Einträge einer Spalte auf einmal, in drei Schritten wie punkte(): wörtlich, Buchstabenfolge, Tippfehler
function alleBewerten (index, q, nurWoertlich, tippfehler) {
  let ergebnis
  const mu = index.muster
  if (mu && !/\d/.test(q)) {
    // Ohne Ziffern im Begriff reicht es, jedes Muster einmal zu bewerten
    const je = woertlichUndFolge(mu.index, q, nurWoertlich)
    ergebnis = { alle: new Uint8Array(index.anzahl), treffer: 0 }
    if (je.treffer) {
      for (let c = 0; c < index.anzahl; c++) {
        const s = je.alle[mu.nr[c]]
        if (s) { ergebnis.alle[c] = s; ergebnis.treffer++ }
      }
    }
  } else {
    ergebnis = woertlichUndFolge(index, q, nurWoertlich)
  }
  if (tippfehler && q.length >= 4) ergebnis.treffer += tippfehlerVerteilen(index, q, ergebnis.alle)
  return ergebnis
}

function woertlichUndFolge (index, q, nurWoertlich) {
  const { alles, starts, anzahl } = index
  // Punkte 0 bis 165 passen in ein Byte
  const alle = new Uint8Array(anzahl)
  const L = q.length
  let treffer = 0

  if (index.art === 'werte') {
    const karten = index.masken
    const ziffer = q.charCodeAt(0) - 48
    if (L === 1 && ziffer >= 0 && ziffer <= 9) {
      // Eine Ziffer: die Karte sagt schon, wo sie zuerst steht und ob der Text nur aus ihr besteht
      const stelle = ziffer * 2
      for (let c = 0; c < anzahl; c++) {
        const k = karten[c]
        const s = EINE_ZIFFER[((k >>> stelle) & 3) | ((k >>> 26) & 4)]
        alle[c] = s
        treffer += s > 0 ? 1 : 0
      }
      return { alle, treffer }
    }
    // Sonst nur Einträge ansehen, die alle Zeichen und Zeichenpaare von q enthalten
    const bedarf = ziffernBedarf(q)
    const paarBedarf = ziffernPaare(q)
    const paare = index.paare
    for (let c = 0; c < anzahl; c++) {
      if ((paarBedarf & ~paare[c]) !== 0) continue
      const k = karten[c]
      if ((bedarf & ~(k | (k >>> 1))) !== 0) continue
      const von = starts[c]
      const bis = starts[c + 1] - 1
      const i = findeIn(alles, q, von, bis)
      if (i < 0) continue
      let s = GENAU
      if (i === von) s += 25
      else if (!wortzeichen(alles.charCodeAt(i - 1))) s += 15
      if (bis - von === L) s += 40
      alle[c] = s
      treffer++
    }
    return { alle, treffer }
  }

  // Wörtlich: ein Durchgang über alle Texte, je Eintrag zählt die erste Fundstelle
  let e = 0
  for (let i = alles.indexOf(q); i >= 0;) {
    while (starts[e + 1] <= i) e++
    const pos = i - starts[e]
    let s = GENAU
    if (pos === 0) s += 25
    else if (!wortzeichen(alles.charCodeAt(i - 1))) s += 15
    if (starts[e + 1] - 1 - starts[e] === L) s += 40
    alle[e] = s
    treffer++
    i = alles.indexOf(q, starts[e + 1])
  }
  if (nurWoertlich) return { alle, treffer }

  // Buchstabenfolge: nur, wo alle Buchstaben von q vorkommen
  const qMaske = maske(q)
  if (L >= 2) {
    const masken = index.masken
    const grenze = L * 2 + 2
    for (let c = 0; c < anzahl; c++) {
      if (alle[c] !== 0 || (qMaske & ~masken[c]) !== 0) continue
      const s = spanne(alles, q, starts[c], starts[c + 1] - 1, grenze)
      if (s > 0) { alle[c] = Math.max(1, 70 - (s - L) * 3); treffer++ }
    }
  }

  return { alle, treffer }
}

// Tippfehler: je verschiedenem Wort einmal rechnen, dann auf die Stufen mit diesem Wort verteilen, die noch nichts haben
function tippfehlerVerteilen (index, q, alle) {
  const w = index.woerter
  const L = q.length
  const grenze = L >= 8 ? 2 : 1
  const qMaske = maske(q)
  const eins = []
  const zwei = []
  for (let k = 0; k < w.liste.length; k++) {
    const laenge = w.laengen[k]
    if (laenge < L - grenze || (L < 5 && laenge > L + grenze)) continue
    // Mit Abstand <= grenze fehlen höchstens grenze Buchstaben von q im Wort
    if (bits(qMaske & ~w.masken[k]) > grenze) continue
    const d = wortAbstand(w.liste[k], q, grenze)
    if (d === 1) eins.push(k)
    else if (d === 2) zwei.push(k)
  }
  let treffer = 0
  for (const [liste, s] of [[eins, 40], [zwei, 30]]) {
    for (const k of liste) {
      for (let j = w.start[k]; j < w.ende[k]; j++) {
        const c = w.stufen[j]
        if (alle[c] === 0) { alle[c] = s; treffer++ }
      }
    }
  }
  return treffer
}

// Erste Stelle von q in t[von, bis), sonst -1
function findeIn (t, q, von, bis) {
  const L = q.length
  const erster = q.charCodeAt(0)
  weiter: for (let k = von; k <= bis - L; k++) {
    if (t.charCodeAt(k) !== erster) continue
    for (let j = 1; j < L; j++) if (t.charCodeAt(k + j) !== q.charCodeAt(j)) continue weiter
    return k
  }
  return -1
}

function bits (x) {
  x = x - ((x >>> 1) & 0x55555555)
  x = (x & 0x33333333) + ((x >>> 2) & 0x33333333)
  return (((x + (x >>> 4)) & 0x0f0f0f0f) * 0x01010101) >>> 24
}

// Für einen einzelnen Text, gleich wie alleBewerten
function punkte (t, q, nurWoertlich, tippfehler) {
  if (!t) return 0
  const i = t.indexOf(q)
  if (i >= 0) {
    let s = GENAU
    if (i === 0) s += 25
    else if (!wortzeichen(t.charCodeAt(i - 1))) s += 15
    if (t.length === q.length) s += 40
    return s
  }
  if (nurWoertlich) return 0
  if (q.length >= 2) {
    const s = spanne(t, q, 0, t.length, q.length * 2 + 2)
    if (s > 0) return Math.max(1, 70 - (s - q.length) * 3)
  }
  if (tippfehler && q.length >= 4) {
    const d = tippfehlerAbstand(t, q)
    if (d > 0) return 50 - d * 10
  }
  return 0
}

// Kürzeste Strecke in t[von, bis), in der q als Buchstabenfolge steht, der erste Buchstabe an einem Wortanfang.
// Längere Strecken als grenze zählen nicht (0).
function spanne (t, q, von, bis, grenze) {
  const L = q.length
  const erster = q.charCodeAt(0)
  let beste = 0
  for (let start = von; start < bis; start++) {
    if (t.charCodeAt(start) !== erster || (start > von && wortzeichen(t.charCodeAt(start - 1)))) continue
    const ende = Math.min(bis, start + grenze)
    let j = 1
    let k = start + 1
    for (; k < ende && j < L; k++) if (t.charCodeAt(k) === q.charCodeAt(j)) j++
    if (j < L) {
      if (k >= bis) break
      continue
    }
    if (!beste || k - start < beste) beste = k - start
    if (beste === L) break
  }
  return beste
}

// Ein Tippfehler bei kurzen Begriffen, zwei ab acht Buchstaben.
// Ab fünf Buchstaben auch gegen Wortanfänge, damit halb getippte Wörter mit Fehler finden.
function tippfehlerAbstand (t, q) {
  const grenze = q.length >= 8 ? 2 : 1
  let beste = 0
  for (const wort of woerterTeilen(t)) {
    const d = wortAbstand(wort, q, grenze)
    if (d && (!beste || d < beste)) beste = d
    if (beste === 1) return 1
  }
  return beste
}

// Kleinster Abstand (1 bis grenze) zwischen q und dem Wort oder seinem Anfang; 0, wenn keiner passt
function wortAbstand (wort, q, grenze) {
  let beste = 0
  for (const k of tippfehlerKandidaten(wort, q, grenze)) {
    const d = abstand(k, q, grenze)
    if (d > 0 && d <= grenze && (!beste || d < beste)) beste = d
    if (beste === 1) return 1
  }
  return beste
}

function tippfehlerKandidaten (wort, q, grenze) {
  if (wort.length < q.length - grenze) return []
  const ganz = wort.length <= q.length + grenze ? [wort] : []
  if (q.length < 5) return ganz
  return [...ganz, wort.slice(0, q.length), wort.slice(0, q.length + 1)]
}

// Editierabstand mit Vertauschung, bricht ab, sobald er über der Grenze liegt
function abstand (a, b, grenze) {
  if (a === b) return 0
  if (Math.abs(a.length - b.length) > grenze) return grenze + 1
  let vorvorige = null
  let vorige = Array.from({ length: b.length + 1 }, (_, j) => j)
  for (let i = 1; i <= a.length; i++) {
    const aktuell = [i]
    let kleinste = i
    for (let j = 1; j <= b.length; j++) {
      const kosten = a[i - 1] === b[j - 1] ? 0 : 1
      let d = Math.min(vorige[j] + 1, aktuell[j - 1] + 1, vorige[j - 1] + kosten)
      if (vorvorige && i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) d = Math.min(d, vorvorige[j - 2] + 1)
      aktuell[j] = d
      if (d < kleinste) kleinste = d
    }
    if (kleinste > grenze) return grenze + 1
    vorvorige = vorige
    vorige = aktuell
  }
  return vorige[b.length]
}

// Markieren: Treffer im angezeigten Text hervorheben ----

export function zelleMarkieren (text, begriffe, spaltenIndex) {
  const relevant = begriffe.filter(b => !b.ausschluss && (b.art === 'wort' || b.art === 'phrase') && (b.spalte === null || b.spalte === spaltenIndex))
  if (!relevant.length) return null

  const { t, karte } = mitKarte(text)
  const stellen = []
  for (const b of relevant) {
    const q = b.wert
    let gefunden = false
    for (let i = t.indexOf(q); i >= 0; i = t.indexOf(q, i + q.length)) {
      stellen.push([i, i + q.length])
      gefunden = true
    }
    if (gefunden || b.art === 'phrase' || /\d/.test(q)) continue
    const folge = folgeStellen(t, q)
    if (folge) { for (const i of folge) stellen.push([i, i + 1]); continue }
    if (q.length >= 4) {
      const wort = tippfehlerWort(t, q)
      if (wort) stellen.push(wort)
    }
  }
  if (!stellen.length) return null

  // Stellen im normalisierten Text auf den Originaltext zurückführen
  const an = new Uint8Array(text.length)
  for (const [von, bis] of stellen) for (let i = von; i < bis && i < karte.length; i++) an[karte[i]] = 1
  let html = ''
  let offen = false
  for (let i = 0; i < text.length; i++) {
    if (an[i] && !offen) { html += '<mark>'; offen = true }
    if (!an[i] && offen) { html += '</mark>'; offen = false }
    html += escapeZeichen(text[i])
  }
  if (offen) html += '</mark>'
  return html
}

// Trifft ein Zahlen-, Datums- oder Ja/Nein-Wert die Suche? Dann wird die ganze Zelle hinterlegt
export function zelleTrifft (spalte, r, begriffe) {
  for (const b of begriffe) {
    if (b.ausschluss || b.art === 'fehler') continue
    if (b.art === 'vergleich') { if (b.spalte === spalte.index) return true; continue }
    if (b.spalte !== null && b.spalte !== spalte.index) continue
    if (b.art === 'gleich') continue
    const q = spalte.typ === 'zahl' ? kommaZuPunkt(b.wert) : b.wert
    if (b.spalte === null && !spaltePasst(spalte, q)) continue
    const index = suchindex(spalte)
    const c = index.codes ? index.codes[r] : r
    if (c >= 0 && eintrag(index, c).includes(q)) return true
  }
  return false
}

function mitKarte (s) {
  if (!/[^\x00-\x7f]/.test(s)) return { t: s.toLowerCase(), karte: Array.from({ length: s.length }, (_, i) => i) }
  let t = ''
  const karte = []
  for (let i = 0; i < s.length; i++) {
    const n = normalisieren(s[i])
    for (let k = 0; k < n.length; k++) { t += n[k]; karte.push(i) }
  }
  return { t, karte }
}

function folgeStellen (t, q) {
  const s = spanne(t, q, 0, t.length, q.length * 2 + 2)
  if (!s) return null
  for (let start = t.indexOf(q[0]); start >= 0; start = t.indexOf(q[0], start + 1)) {
    if (start > 0 && wortzeichen(t.charCodeAt(start - 1))) continue
    const stellen = [start]
    for (let k = start + 1; k < t.length && stellen.length < q.length; k++) if (t[k] === q[stellen.length]) stellen.push(k)
    if (stellen.length === q.length && stellen[stellen.length - 1] - start + 1 === s) return stellen
  }
  return null
}

function tippfehlerWort (t, q) {
  const grenze = q.length >= 8 ? 2 : 1
  const muster = /[a-z0-9\u0080-￿]+/g
  let m
  while ((m = muster.exec(t))) {
    const wort = m[0]
    for (const k of tippfehlerKandidaten(wort, q, grenze)) {
      const d = abstand(k, q, grenze)
      if (d > 0 && d <= grenze) return [m.index, m.index + k.length]
    }
  }
  return null
}

const ERSATZ = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }
function escapeZeichen (c) {
  return ERSATZ[c] ?? c
}
