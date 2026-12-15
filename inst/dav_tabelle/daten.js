// Daten: laden, prüfen, umrechnen, formatieren, Suchindex, sortieren, zusammenfassen.
// Alles, was mit den Werten selbst passiert, steht in dieser Datei.

const LOCALE = 'de-AT'
const BALKEN = 32
const ART = { text: 'i32', faktor: 'i32', logisch: 'i8', zahl: 'f64', datum: 'f64', zeit: 'f64' }
const BREITE = { i32: 4, i8: 1, f64: 8 }
const LE = new Uint8Array(new Uint32Array([1]).buffer)[0] === 1
const STUECK = 2000 // Zeilen oder Stufen je Schritt beim Aufbau im Hintergrund
const ZIFFERN = 7 << 26 // Bits der Ziffern in maske()
const RANG_VORAUS = 50000 // ab so vielen Stufen den Rang fürs Sortieren schon im Hintergrund bauen
const FREI_BIS = 6e6 // so viele Zahlen aus Spalten mit fast nur verschiedenen Werten durchsucht die freie Suche, mehr wird zu langsam

// Holen ----

// daten.json (Kopf) und daten.bin (Werte) baut dav_tabelle_daten_bauen() in R/dav_tabelle.R beim Start, der R-Server liefert sie aus
// Jede Anfrage an R nennt das Blatt aus der Adresse (?blatt=…), so rechnet R mit dem Blatt, das hier zu sehen ist
export function adresse (datei) {
  return datei + location.search
}

export async function datenLaden () {
  const [kopf, block] = await Promise.all(['daten.json', 'daten.bin'].map(datei => fetch(adresse(datei), { cache: 'no-store' })))
  for (const a of [kopf, block]) {
    if (!a.ok) {
      const fehler = await a.json().then(j => j.fehler, () => null)
      throw new Error(fehler ?? `Die Daten kamen nicht an (${a.status}). Bitte dav_tabelle() neu aufrufen.`)
    }
  }
  const [roh, puffer] = await Promise.all([kopf.json(), block.arrayBuffer()])
  return datenLesen(roh, puffer)
}

// Prüfen ----

function datenLesen (roh, puffer) {
  const n = roh.n
  if (!Number.isInteger(n) || n < 0) throw kaputt('Die Zeilenzahl fehlt.')
  if (!Array.isArray(roh.spalten)) throw kaputt('Die Spalten fehlen.')
  if (roh.bytes !== puffer.byteLength) {
    throw kaputt(`daten.bin hat ${zahl(puffer.byteLength)} statt ${zahl(roh.bytes ?? 0)} Bytes.`)
  }
  const spalten = roh.spalten.map((s, i) => spalteUmrechnen(s, i, n, puffer))
  freieSucheFestlegen(spalten)
  return {
    titel: roh.titel,
    objekt: roh.objekt,
    n,
    ki: roh.ki,
    hinweise: roh.hinweise ?? [],
    zeilennamen: roh.zeilennamen,
    spalten,
    // Nur bei Dateien: Fußnoten und gelesene Zeichen; bei mehreren Blättern ihre Liste
    notizen: roh.notizen ?? null,
    blatt: roh.blatt ?? null,
    blaetter: roh.blaetter ?? null
  }
}

function kaputt (text) {
  return new Error(`${text} Die Daten sind beschädigt oder unvollständig, bitte dav_tabelle() neu aufrufen.`)
}

// Werte einer Spalte als Sicht auf daten.bin, ohne Kopie
function werteLesen (s, n, puffer) {
  const art = ART[s.typ]
  const p = s.puffer
  if (!art) throw kaputt(`Spalte „${s.name}“ hat den unbekannten Typ „${s.typ}“.`)
  if (!p || p.art !== art) throw kaputt(`Spalte „${s.name}“: Die Werte fehlen oder haben das falsche Format.`)
  if (p.n !== n) throw kaputt(`Spalte „${s.name}“ hat ${zahl(p.n ?? 0)} statt ${zahl(n)} Werte.`)
  const breite = BREITE[art]
  if (!Number.isInteger(p.start) || p.start < 0 || p.start % 8 !== 0 || p.start + n * breite > puffer.byteLength) {
    throw kaputt(`Spalte „${s.name}“ liegt außerhalb von daten.bin.`)
  }
  if (art === 'i8') return new Int8Array(puffer, p.start, n)
  const Typ = art === 'i32' ? Int32Array : Float64Array
  if (LE) return new Typ(puffer, p.start, n)
  // Rechner mit Big-Endian: umkopieren
  const dv = new DataView(puffer, p.start, n * breite)
  const a = new Typ(n)
  for (let i = 0; i < n; i++) a[i] = art === 'i32' ? dv.getInt32(i * 4, true) : dv.getFloat64(i * 8, true)
  return a
}

// Umrechnen: jede Spalte bekommt text(r) für die Anzeige, textGenau(r) mit allen Stellen und istNA(r) ----

function spalteUmrechnen (s, index, n, puffer) {
  const spalte = { name: s.name, typ: s.typ, klasse: s.klasse, index, n, rechts: false, gerundet: false }
  const werte = werteLesen(s, n, puffer)

  if (s.typ === 'text' || s.typ === 'faktor') {
    // Code der Stufe je Zeile, -1 heißt NA; eine Stufe NA (addNA) heißt so
    if (!Array.isArray(s.stufen)) throw kaputt(`Spalte „${s.name}“: Die Werte fehlen.`)
    const stufen = s.stufen.some(x => typeof x !== 'string') ? s.stufen.map(x => x === null ? 'NA' : String(x)) : s.stufen
    for (let r = 0; r < n; r++) {
      const c = werte[r]
      if (c < -1 || c >= stufen.length) throw kaputt(`Spalte „${s.name}“, Zeile ${zahl(r + 1)}: Code ${c} passt zu keinem Wert.`)
    }
    const text = r => werte[r] < 0 ? null : stufen[werte[r]]
    Object.assign(spalte, { stufen, codes: werte, geordnet: !!s.geordnet, text, textGenau: text, istNA: r => werte[r] < 0 })
    return spalte
  }

  if (s.typ === 'logisch') {
    for (let r = 0; r < n; r++) {
      if (werte[r] < -1 || werte[r] > 1) throw kaputt(`Spalte „${s.name}“, Zeile ${zahl(r + 1)}: ${werte[r]} ist kein ja/nein-Wert.`)
    }
    const text = r => werte[r] < 0 ? null : (werte[r] ? 'TRUE' : 'FALSE')
    Object.assign(spalte, { werte, text, textGenau: text, istNA: r => werte[r] < 0 })
    return spalte
  }

  // Zahl, Datum, Zeitpunkt: NA und NaN kommen als NaN, die Liste nan sagt, welche echte NaN sind
  const nan = s.nan ?? []
  let echtesNaN = null
  if (nan.length) {
    echtesNaN = new Uint8Array(n)
    for (const r of nan) {
      if (!Number.isInteger(r) || r < 0 || r >= n || !Number.isNaN(werte[r])) throw kaputt(`Spalte „${s.name}“: Die NaN-Liste passt nicht zu den Werten.`)
      echtesNaN[r] = 1
    }
  }
  spalte.bereich = bereichFinden(werte)

  if (s.typ === 'datum') {
    Object.assign(spalte, { format: isoDatum, formatGenau: isoDatum, achse: isoDatum, lesen: datumLesen })
  } else if (s.typ === 'zeit') {
    const z = zeitWerkzeug(s.tz, werte, spalte.bereich)
    // tz steht im Spaltenkopf, zone ist die Zone, in der gerechnet wird
    const tz = z.bekannt ? s.tz ?? null : `${s.tz} · unbekannt, gezeigt in UTC`
    Object.assign(spalte, { tz, zone: z.bekannt ? s.tz ?? null : 'UTC', format: z.format, formatGenau: z.format, formatOrtszeit: z.formatOrtszeit, achse: sek => z.format(sek).split(' ')[0], lesen: z.lesen, vorbereiten: z.vorbereiten })
    // Ortszeit je Zeile, erst wenn eine Suche sie braucht
    let ortszeiten = null
    spalte.ortszeiten = () => {
      if (!ortszeiten) {
        z.vorbereiten(Infinity)
        ortszeiten = new Float64Array(n)
        for (let r = 0; r < n; r++) ortszeiten[r] = Number.isFinite(werte[r]) ? z.ortszeit(werte[r]) : werte[r]
      }
      return ortszeiten
    }
  } else {
    const d = zahlDarstellung(s, werte, spalte.bereich)
    Object.assign(spalte, {
      einheit: s.einheit ?? null,
      ganzzahl: !!s.ganzzahl,
      dezimalen: d.dezimalen,
      stellen: d.stellen,
      gerundet: d.gerundet,
      rechts: true,
      ohneTrennung: d.ohne,
      format: d.format,
      formatGenau: d.formatGenau,
      anzeigeSuchtext: d.suchtext,
      achse: achsenFormat(d.ohne),
      lesen: text => {
        const z = zahlLesen(text)
        return Number.isNaN(z) ? null : { von: z, bis: z, punkt: true }
      }
    })
  }

  // Ohne endliche Werte (Spalte nur NA) bleibt die Achse leer statt „0“ oder „1970-01-01“
  const achse = spalte.achse
  spalte.achse = v => v === null || !Number.isFinite(v) ? '' : achse(v)

  const mit = f => r => {
    const v = werte[r]
    if (Number.isNaN(v)) return echtesNaN && echtesNaN[r] ? 'NaN' : null
    if (!Number.isFinite(v)) return v > 0 ? 'Inf' : '-Inf'
    return f(v)
  }
  Object.assign(spalte, {
    werte,
    text: mit(spalte.format),
    textGenau: mit(spalte.formatGenau),
    istNA: r => Number.isNaN(werte[r])
  })
  return spalte
}

// Formatieren ----

export function isoDatum (tage) {
  return kalenderTag(Math.floor(tage)) ?? String(tage)
}

const TAG = 86400
const BLOCK = 64 * TAG // Tabelle der Zeitumstellungen nur in Blöcken, in denen Werte liegen
const ZYKLUS = 146097 // Tage in 400 Jahren, danach wiederholen sich Datum und Wochentag
const WEIT = 680 * ZYKLUS * TAG // rund Jahr 274 000, plus ein Zyklus und ein Tag noch in Date
const FERN = 1e12 // rund Jahr 33 700 und -29 700, weit nach der letzten und vor der ersten Umstellung jeder Zone
// Jahre, die R noch richtig zeigt: ab 1900 als int gezählt, INT_MIN ist NA; über INT_MAX läuft das Jahr über
const JAHR_MAX = 2147483647
const JAHR_MIN = -2147481747
const TAGE_MAX = 784351576776 // 2147483647-12-31, der letzte Tag, den kalenderTag() zeigt

// Ganzer Tag seit 1970 als 2024-03-01; jenseits von Date in 400-Jahr-Schritten. null, wo R NA zeigt
function kalenderTag (tage) {
  const zyklen = Math.abs(tage) > 1e8 ? Math.floor(tage / ZYKLUS) : 0
  const d = new Date((tage - zyklen * ZYKLUS) * 864e5)
  const j = d.getUTCFullYear() + 400 * zyklen
  if (!(j >= JAHR_MIN && j <= JAHR_MAX)) return null
  // Jahr wie in R: 0000 ist 1 v. Chr., davor -001
  const jahr = j < 0 ? '-' + String(-j).padStart(3, '0') : String(j).padStart(4, '0')
  return `${jahr}-${zwei(d.getUTCMonth() + 1)}-${zwei(d.getUTCDate())}`
}

// s ganze Sekunden seit 1970 plus abstand als 2024-03-01 14:05:00, ohne Date. null, wo R NA zeigt
function zeitText (s, abstand) {
  if (!(Math.abs(s) < 1e17)) return null
  // Erst zerlegen, dann den Abstand dazu: so stimmt es auch über 2^53 auf die Sekunde
  let tage = Math.floor(s / TAG)
  // Liegt schon der Tag in UTC nach dem letzten Jahr, zeigt R je nach Zone NA: dann lieber die Zahl. Vor dem ersten Jahr zeigt R das Datum
  if (tage > TAGE_MAX) return null
  let rest = s - tage * TAG + abstand
  while (rest < 0) { rest += TAG; tage-- }
  while (rest >= TAG) { rest -= TAG; tage++ }
  const datum = kalenderTag(tage)
  if (datum === null) return null
  const minuten = Math.floor(rest / 60)
  return `${datum} ${zwei(Math.floor(minuten / 60))}:${zwei(minuten % 60)}:${zwei(rest % 60)}`
}

// Ortszeit als 2024-03-01 14:05:00 in der Zeitzone der Spalte. Intl ist langsam: Für die Werte der Spalte steht
// der Abstand zu UTC in einer Tabelle der Zeitumstellungen, wenn das weniger Abfragen braucht; sonst wird er je Stunde gemerkt.
function zeitWerkzeug (tz, werte, bereich) {
  const optionen = { era: 'short', year: 'numeric', month: 'numeric', day: 'numeric', hour: 'numeric', minute: 'numeric', second: 'numeric', hourCycle: 'h23' }
  // R liest GMT+1 und UTC-3 als POSIX-Zone (GMT+1 ist UTC-1), Etc/GMT+1 zählt genauso
  const posix = /^(GMT|UTC)([+-])(\d{1,2})$/.exec(tz ?? '')
  let f
  let bekannt = true
  try {
    // +01:00 kennt Intl als UTC+1, R liest es je nach System anders: lieber als unbekannt zeigen
    if (/^[+-]?\d/.test(tz ?? '')) throw new RangeError(tz)
    f = new Intl.DateTimeFormat('en-US', { ...optionen, timeZone: posix ? `Etc/GMT${posix[2]}${Number(posix[3])}` : tz || undefined })
  } catch {
    f = new Intl.DateTimeFormat('en-US', { ...optionen, timeZone: 'UTC' })
    bekannt = false
  }
  const vorChristus = f.formatToParts(new Date(-1e14)).find(t => t.type === 'era')?.value ?? 'BC'
  // Abstand zu UTC in Sekunden; vor Christus zählt das Jahr rückwärts, 1 v. Chr. ist das Jahr 0
  const genau = sek => {
    const teile = {}
    for (const t of f.formatToParts(new Date(sek * 1000))) teile[t.type] = t.value
    const jahr = teile.era === vorChristus ? 1 - Number(teile.year) : Number(teile.year)
    return wandzeit(jahr, +teile.month, +teile.day, +teile.hour % 24, +teile.minute, +teile.second) - sek
  }

  // Abstand je Abschnitt von laenge Sekunden gemerkt. Stellt die Zone darin um (St. John's, Lord Howe mitten in der Stunde),
  // sucht die Halbierung die Sekunde; null: mehr als eine Umstellung, dann je Wert fragen
  const merken = laenge => {
    const gemerkt = new Map()
    return sek => {
      const k = Math.floor(sek / laenge)
      let a = gemerkt.get(k)
      if (a === undefined) {
        const anfang = k * laenge
        a = genau(anfang)
        const ende = genau(anfang + laenge - 1)
        if (ende !== a) {
          let vor = anfang
          let nach = anfang + laenge - 1
          while (nach - vor > 1) {
            const mitte = Math.floor((vor + nach) / 2)
            if (genau(mitte) === a) vor = mitte
            else nach = mitte
          }
          a = genau(nach) === ende ? { wechsel: nach, vor: a, nach: ende } : null
        }
        gemerkt.set(k, a)
      }
      if (a === null) return genau(Math.floor(sek))
      if (typeof a === 'number') return a
      return sek < a.wechsel ? a.vor : a.nach
    }
  }
  // Außerhalb der Tabelle je Stunde
  const jeStunde = merken(3600)
  // Ab FERN gilt nur noch die feste Regel der Zone (davor die Ortszeit vor der ersten Umstellung), die sich alle 400 Jahre
  // wiederholt: in ein Fenster ab WEIT geschoben, das noch in Date liegt, und je Tag gemerkt; höchstens 146 097 Tage je Richtung
  const jeTag = merken(TAG)
  const fern = sek => jeTag(sek % (ZYKLUS * TAG) + Math.sign(sek) * WEIT)

  // Tabelle: ab beginn[i] gilt abstand[i]. Je Tag abgetastet; ändert sich der Abstand bis zum nächsten Tag,
  // sucht die Halbierung die Sekunde der Umstellung. Hin und zurück am selben Tag gibt es in keiner Zeitzone.
  // Nur für Werte vor FERN, ein ferner Ausreißer macht die Tabelle nicht unmöglich
  const nah = Math.abs(bereich.min) < FERN && Math.abs(bereich.max) < FERN ? bereich : bereichFinden(werte, FERN)
  const erster = nah.endlich ? Math.floor(nah.min / BLOCK) : 0
  const bloecke = nah.endlich ? Math.floor(nah.max / BLOCK) - erster + 1 : 0
  let machbar = bloecke > 0 && bloecke <= 6e5
  let ab = null // je Block die erste Zeile der Tabelle, die dort gilt; -1: keine Werte im Block
  let bau = null
  let tabelle = null
  const vorbereiten = frist => {
    if (tabelle || !machbar) return true
    if (!bau) {
      ab = new Int32Array(bloecke).fill(-1)
      let anzahl = 0
      for (let r = 0; r < werte.length; r++) {
        const v = werte[r]
        if (!Number.isFinite(v) || Math.abs(v) >= FERN) continue
        const b = Math.floor(v / BLOCK) - erster
        if (ab[b] < 0) { ab[b] = 0; anzahl++ }
      }
      // Lohnt nur, wenn es weniger Abfragen braucht als je Stunde (zwei je verschiedener Stunde)
      if (!stundenUeber(werte, anzahl * (BLOCK / TAG) / 2)) {
        machbar = false
        ab = null
        return true
      }
      bau = { b: 0, t: 0, a: 0, beginn: [], abstand: [] }
    }
    while (bau.b < bloecke) {
      const b = bau.b++
      if (ab[b] < 0) continue
      if (b === 0 || ab[b - 1] < 0) {
        bau.t = (erster + b) * BLOCK
        bau.a = genau(bau.t)
        bau.beginn.push(bau.t)
        bau.abstand.push(bau.a)
      }
      ab[b] = bau.beginn.length - 1
      for (let k = 0; k < BLOCK / TAG; k++) {
        const morgen = bau.t + TAG
        const a = genau(morgen)
        // Auch mehrere Umstellungen am selben Tag: jede einzeln suchen
        let von = bau.t
        let jetzt = bau.a
        while (jetzt !== a) {
          let vor = von
          let nach = morgen
          while (nach - vor > 1) {
            const mitte = Math.floor((vor + nach) / 2)
            if (genau(mitte) === jetzt) vor = mitte
            else nach = mitte
          }
          jetzt = genau(nach)
          bau.beginn.push(nach)
          bau.abstand.push(jetzt)
          von = nach
        }
        bau.t = morgen
        bau.a = a
      }
      if (performance.now() > frist) return false
    }
    tabelle = { beginn: Float64Array.from(bau.beginn), abstand: Float64Array.from(bau.abstand) }
    bau = null
    return true
  }
  const abstand = sek => {
    if (Math.abs(sek) >= FERN) return fern(sek)
    const b = Math.floor(sek / BLOCK) - erster
    if (!tabelle || !(b >= 0 && b < bloecke) || ab[b] < 0) return jeStunde(sek)
    // Ab dem Anfang des Blocks bis zur letzten Umstellung vor sek, meist kein Schritt
    const { beginn } = tabelle
    let i = ab[b]
    while (i + 1 < beginn.length && beginn[i + 1] <= sek) i++
    return tabelle.abstand[i]
  }
  // Ortszeit: Sekunden, als stünde die Uhrzeit der Zelle in UTC
  const ortszeit = sek => sek + abstand(sek)
  // Bruchteile abgeschnitten wie in R, auch vor 1970; wo R NA zeigt, bleibt die Zahl stehen
  const formatOrtszeit = w => zeitText(Math.floor(w), 0) ?? String(w)
  const format = sek => {
    const s = Math.floor(sek)
    return zeitText(s, abstand(s)) ?? String(sek)
  }
  // Erster Zeitpunkt mit dieser Ortszeit: in der doppelten Stunde im Herbst der frühere,
  // in der Lücke im Frühjahr ihr Ende (luecke: true)
  const zeitpunkt = w => {
    const a1 = abstand(w - 86400)
    const a2 = abstand(w + 86400)
    const moeglich = [w - a1, w - a2].filter(u => ortszeit(u) === w)
    if (moeglich.length) return { sek: Math.min(...moeglich), luecke: false }
    let vor = w - Math.max(a1, a2)
    let nach = w - Math.min(a1, a2)
    while (nach - vor > 1) {
      const mitte = Math.floor((vor + nach) / 2)
      if (ortszeit(mitte) >= w) nach = mitte
      else vor = mitte
    }
    return { sek: nach, luecke: true }
  }
  // Datum und Minute als Bereich in Ortszeit; mit Uhrzeit dazu der Zeitpunkt für <, <=, >, >=
  const lesen = text => {
    const b = zeitBereichLesen(text)
    return b && { von: b.von, bis: b.bis, punkt: false, uhrzeit: b.uhrzeit, zeitpunkt: zeitpunkt(b.von) }
  }
  return { format, formatOrtszeit, ortszeit, lesen, vorbereiten, bekannt }
}

// Liegen die Werte vor FERN in mehr als grenze verschiedenen Stunden? Hört auf, sobald es so viele sind
function stundenUeber (werte, grenze) {
  const gesehen = new Set()
  let vorige = NaN
  for (let r = 0; r < werte.length; r++) {
    const v = werte[r]
    if (!Number.isFinite(v) || Math.abs(v) >= FERN) continue
    const stunde = Math.floor(v / 3600)
    if (stunde === vorige) continue
    vorige = stunde
    gesehen.add(stunde)
    if (gesehen.size > grenze) return true
  }
  return false
}

function zwei (x) {
  return x < 10 ? '0' + x : String(x)
}

// Stellen fest je Spalte, damit die Kommas untereinander stehen.
// Bis 3 Nachkommastellen alle zeigen; mehr: nach Größenordnung kürzen, textGenau zeigt dann den vollen Wert.
function zahlDarstellung (s, werte, bereich) {
  const ohne = ohneTausender(s.name, werte, s.ganzzahl)
  const dezimalen = Number.isInteger(s.dezimalen) ? s.dezimalen : dezimalenZaehlen(werte)
  let stellen = s.ganzzahl && dezimalen === 0 ? 0 : Math.min(dezimalen, 3)
  let gerundet = false
  if (dezimalen >= 4) {
    stellen = Math.min(4, Math.max(1, 3 - Math.floor(Math.log10(typischerBetrag(werte)))))
    gerundet = true
  }
  if (bereich.endlich && Math.max(Math.abs(bereich.min), Math.abs(bereich.max)) >= 1e15) gerundet = true

  const nf = new Intl.NumberFormat(LOCALE, { minimumFractionDigits: stellen, maximumFractionDigits: stellen, useGrouping: !ohne })
  // Was gerundet 0 ergäbe, steht als Exponent da, sonst sähe es wie 0 aus
  const klein = gerundet ? 0.5 * 10 ** -stellen : 0
  const exponent = v => {
    if (v === 0) return false
    const a = Math.abs(v)
    return a < 1e-4 || a >= 1e15 || a < klein
  }
  const format = v => v === 0 ? nf.format(0) : exponent(v) ? v.toExponential(3).replace('.', ',') : nf.format(v)
  // So, wie die Zelle aussieht, aber ohne Tausender und mit Punkt: damit findet die Suche, was man sieht
  const suchtext = v => exponent(v) ? v.toExponential(3) : v.toFixed(stellen)

  // Ganze Zahlen bis 2^53 sind exakt, die zeigt textGenau ganz; sonst 15 signifikante Stellen
  const voll = new Intl.NumberFormat(LOCALE, { maximumSignificantDigits: 15, useGrouping: !ohne })
  const ganz = new Intl.NumberFormat(LOCALE, { maximumFractionDigits: 0, useGrouping: !ohne })
  const formatGenau = v => {
    const a = Math.abs(v)
    if (v === 0) return voll.format(0)
    if (!Number.isFinite(v)) return Number.isNaN(v) ? 'NaN' : v > 0 ? 'Inf' : '-Inf'
    // BigInt: auch über 2^53 jede Stelle, die das double wirklich hat
    if (Number.isInteger(v) && a < 1e21) return ganz.format(BigInt(v))
    if (a < 1e-6 || a >= 1e21) {
      // 15 Stellen runden double.xmax auf Infinity, dann alle
      const kurz = Number(v.toPrecision(15))
      return String(Number.isFinite(kurz) ? kurz : v).replace('.', ',')
    }
    return voll.format(v)
  }
  return { dezimalen, stellen, gerundet, ohne, format, formatGenau, suchtext }
}

// Nur falls R keine Dezimalen schickt: über alle Werte zählen, ab 4 reicht die Auskunft „viele“
function dezimalenZaehlen (werte) {
  let max = 0
  for (let i = 0; i < werte.length; i++) {
    const v = werte[i]
    if (!Number.isFinite(v) || v === Math.round(v)) continue
    const t = String(Number(v.toPrecision(15)))
    const e = t.indexOf('e')
    const mantisse = e >= 0 ? t.slice(0, e) : t
    const punkt = mantisse.indexOf('.')
    let d = punkt >= 0 ? mantisse.length - punkt - 1 : 0
    if (e >= 0) d -= Number(t.slice(e + 1))
    if (d > max) max = d
    if (max >= 4) return 7
  }
  return max
}

// Median der Beträge, an bis zu 2000 endlichen Werten ungleich 0
function typischerBetrag (werte) {
  const schritt = Math.max(1, Math.floor(werte.length / 2000))
  const probe = []
  for (let i = 0; i < werte.length && probe.length < 2000; i += schritt) {
    const v = werte[i]
    if (Number.isFinite(v) && v !== 0) probe.push(Math.abs(v))
  }
  if (!probe.length) return 1
  probe.sort((a, b) => a - b)
  return probe[Math.floor(probe.length / 2)]
}

// Kurz für die Achse unter der Verteilung: 1,2 Mio. statt 1 234 567, Jahre ohne Trennung
function achsenFormat (ohne) {
  return v => {
    const a = Math.abs(v)
    // Sehr kleine und sehr große Beträge wie in der Zelle, sonst stünde 0 oder „10 000 000 000 Bio.“ da
    if (v !== 0 && (a < 1e-3 || a >= 1e15)) return v.toExponential(1).replace('.', ',')
    // Unter 1 zwei geltende Ziffern: 0,0012 statt 0
    const klein = v !== 0 && a < 1 ? Math.max(2, 1 - Math.floor(Math.log10(a))) : 2
    if (ohne) return new Intl.NumberFormat(LOCALE, { useGrouping: false, maximumFractionDigits: a < 10 ? klein : 0 }).format(v)
    return new Intl.NumberFormat(LOCALE, { notation: a >= 1e4 ? 'compact' : 'standard', maximumFractionDigits: a < 10 ? klein : 1 }).format(v)
  }
}

// Jahreszahlen, Kennziffern und Codes ohne Tausendertrennung
function ohneTausender (name, werte, ganzzahl) {
  if (/jahr|year|(^|_)id($|_)|plz|postleit|gkz|code|kennz|nummer|(^|_)nr($|_)|zip|iso/i.test(name)) return true
  if (!ganzzahl) return false
  const schritt = Math.max(1, Math.floor(werte.length / 2000))
  let gesehen = 0
  for (let i = 0; i < werte.length; i += schritt) {
    const v = werte[i]
    if (!Number.isFinite(v)) continue
    if (v < 1800 || v > 2200) return false
    gesehen++
  }
  return gesehen > 0
}

export function zahl (x) {
  return new Intl.NumberFormat(LOCALE).format(x)
}

export const typName = {
  zahl: 'zahl',
  text: 'text',
  faktor: 'faktor',
  datum: 'datum',
  zeit: 'zeitpunkt',
  logisch: 'logisch'
}

// Getippte Werte lesen, so wie sie in Österreich geschrieben werden ----

// 5000, 5.000, 1.234,5, 3,5, 0.125, -2; nichts Halbes wie 1,234.5
export function zahlLesen (text) {
  const t = text.replace(/\s/g, '')
  if (/^[+-]?inf$/i.test(t)) return t[0] === '-' ? -Infinity : Infinity
  // Tausenderpunkt nur mit 1 bis 3 Ziffern davor, die erste nicht 0: 0.125 bleibt ein Bruch
  if (/^[+-]?[1-9]\d{0,2}(\.\d{3})+(,\d+)?$/.test(t)) return Number(t.replace(/\./g, '').replace(',', '.'))
  if (/^[+-]?(\d+([.,]\d*)?|[.,]\d+)(e[+-]?\d+)?$/i.test(t)) return Number(t.replace(',', '.'))
  return NaN
}

// 2024, 2024-03, 2024-03-01 oder 1.3.2024; null, wenn es kein Kalendertag ist
function kalenderLesen (text) {
  let j, m, t
  let teile = text.match(/^(\d{4})(?:-(\d{1,2})(?:-(\d{1,2}))?)?$/)
  if (teile) {
    j = +teile[1]
    m = teile[2] === undefined ? null : +teile[2]
    t = teile[3] === undefined ? null : +teile[3]
  } else {
    teile = text.match(/^(\d{1,2})\.(\d{1,2})\.(\d{4})$/)
    if (!teile) return null
    j = +teile[3]; m = +teile[2]; t = +teile[1]
  }
  if (m !== null && (m < 1 || m > 12)) return null
  if (t !== null && (t < 1 || t > tageImMonat(j, m))) return null
  return { j, m, t }
}

function tageImMonat (j, m) {
  return new Date(wandzeit(j, m + 1, 1, 0, 0, 0) * 1000 - 864e5).getUTCDate()
}

// Sekunden seit 1970 für eine Kalenderzeit, als wäre sie UTC (auch für Jahre unter 100)
function wandzeit (j, m, t, h, min, s) {
  const d = new Date(0)
  d.setUTCFullYear(j, m - 1, t)
  d.setUTCHours(h, min, s, 0)
  return d.getTime() / 1000
}

// Datum als Bereich von Tagen [von, bis): 2023 ist das ganze Jahr, 2023-06 der ganze Monat
function datumLesen (text) {
  const k = kalenderLesen(text)
  if (!k) return null
  const von = wandzeit(k.j, k.m ?? 1, k.t ?? 1, 0, 0, 0) / 86400
  const bis = k.t !== null ? von + 1 : k.m !== null ? wandzeit(k.j, k.m + 1, 1, 0, 0, 0) / 86400 : wandzeit(k.j + 1, 1, 1, 0, 0, 0) / 86400
  return { von, bis, punkt: false }
}

// Zeitpunkt als Bereich in Ortszeit [von, bis): ein Tag, eine Minute oder eine Sekunde, je nachdem, wie genau getippt wurde
function zeitBereichLesen (text) {
  const teile = text.match(/^(.+?)(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?$/)
  if (!teile) return null
  const k = kalenderLesen(teile[1])
  if (!k) return null
  if (teile[2] === undefined) {
    const d = datumLesen(teile[1])
    return { von: d.von * 86400, bis: d.bis * 86400 }
  }
  const h = +teile[2]
  const min = +teile[3]
  const s = teile[4] === undefined ? null : +teile[4]
  if (k.t === null || h > 23 || min > 59 || (s !== null && s > 59)) return null
  const von = wandzeit(k.j, k.m, k.t, h, min, s ?? 0)
  return { von, bis: von + (s === null ? 60 : 1), uhrzeit: true }
}

// KI-Zeilen und Spanne: Umrechnen, das app.js und tabelle.js brauchen ----

// Antwort von /ki (dav_tabelle_ki_filtern() in R/dav_tabelle_ki.R): Zeilen 0-basiert und aufsteigend
export function kiZeilen (antwort, n) {
  const roh = antwort?.zeilen ?? []
  if (!Array.isArray(roh)) throw new Error('Die Antwort von R passt nicht zur Tabelle: Die Zeilenliste fehlt.')
  const zeilen = new Int32Array(roh.length)
  let vorige = -1
  for (let i = 0; i < roh.length; i++) {
    const z = roh[i]
    if (!Number.isInteger(z) || z < 0 || z >= n) throw new Error(`Die Antwort von R passt nicht zur Tabelle: Zeile ${Number.isInteger(z) ? zahl(z + 1) : String(z)} gibt es nicht.`)
    if (z <= vorige) throw new Error('Die Antwort von R passt nicht zur Tabelle: Zeilen sind doppelt oder nicht sortiert.')
    zeilen[i] = z
    vorige = z
  }
  if (antwort.n !== undefined && antwort.n !== zeilen.length) {
    throw new Error(`Die Antwort von R passt nicht zur Tabelle: ${zahl(antwort.n)} Zeilen gemeldet, aber ${zahl(zeilen.length)} geschickt.`)
  }
  const nNA = antwort.n_na ?? 0
  if (!Number.isInteger(nNA) || nNA < 0 || zeilen.length + nNA > n) {
    throw new Error('Die Antwort von R passt nicht zur Tabelle: Die Zahl der Zeilen mit NA stimmt nicht.')
  }
  return { zeilen, nNA }
}

// Ergebnis einer KI-Auswertung (dav_tabelle_ki_ergebnis_spalten() in R/dav_tabelle_ki.R) prüfen, bevor es angezeigt wird
export function auswertungLesen (a) {
  if (!a || !Array.isArray(a.spalten) || !a.spalten.length) throw new Error('Die Antwort von R passt nicht: Die Auswertung hat keine Spalten.')
  const zeilen = Array.isArray(a.spalten[0].werte) ? a.spalten[0].werte.length : -1
  for (const s of a.spalten) {
    if (typeof s.name !== 'string' || !Array.isArray(s.werte) || s.werte.length !== zeilen) {
      throw new Error('Die Antwort von R passt nicht: Die Spalten der Auswertung sind ungleich lang.')
    }
  }
  const ganz = x => Number.isInteger(x) && x >= 0 ? x : zeilen
  return {
    spalten: a.spalten.map(s => ({ name: s.name, typ: s.typ, gruppe: !!s.gruppe, werte: s.werte })),
    zeilen,
    nGruppen: ganz(a.n_gruppen),
    nErgebnis: ganz(a.n_ergebnis),
    // So geht die Auswertung bei einer Anschlussfrage zurück an R
    spec: { gruppen: a.gruppen ?? [], werte: a.werte ?? [], sortieren: a.sortieren ?? '', hoechstens: a.hoechstens ?? 0 }
  }
}

// Ein Wert der Ergebnistabelle: Zahlen deutsch, höchstens zwei Nachkommastellen, unter 1 drei gültige Stellen.
// Gruppen sind Kategorien wie Jahre oder Kennziffern, darum ohne Tausendertrennung
export function auswertungWert (wert, typ, gruppe = false) {
  if (wert === null || wert === undefined) return 'NA'
  if (typ === 'zahl' && typeof wert === 'number') {
    const betrag = Math.abs(wert)
    const stellen = betrag !== 0 && betrag < 1 ? { maximumSignificantDigits: 3 } : { maximumFractionDigits: 2 }
    return new Intl.NumberFormat(LOCALE, { ...stellen, useGrouping: !gruppe }).format(wert)
  }
  return String(wert)
}

// Für die Zwischenablage: Tabulator zwischen den Spalten, Zahlen ungerundet mit Dezimalkomma und ohne Tausenderpunkt,
// so liest Excel sie in deutscher Einstellung; NA bleibt leer
export function auswertungTsv (a) {
  const feld = t => /[\t\n\r"]/.test(t) ? `"${t.replace(/"/g, '""')}"` : t
  const wert = (w, typ) => {
    if (w === null || w === undefined) return ''
    return typ === 'zahl' && typeof w === 'number' ? String(w).replace('.', ',') : String(w)
  }
  const zeilen = [a.spalten.map(s => feld(s.name)).join('\t')]
  for (let i = 0; i < a.zeilen; i++) zeilen.push(a.spalten.map(s => feld(wert(s.werte[i], s.typ))).join('\t'))
  return zeilen.join('\n')
}

// Größter minus kleinster endlicher Wert; -Infinity, wenn es keinen gibt
export function spanne (spalte) {
  if (!spalte.bereich || !spalte.bereich.endlich) return -Infinity
  return spalte.bereich.max - spalte.bereich.min
}

// Kleinster und größter endlicher Wert; mit grenze nur Beträge darunter
function bereichFinden (werte, grenze = Infinity) {
  let min = Infinity
  let max = -Infinity
  let endlich = 0
  for (let i = 0; i < werte.length; i++) {
    const v = werte[i]
    if (!Number.isFinite(v) || Math.abs(v) >= grenze) continue
    endlich++
    if (v < min) min = v
    if (v > max) max = v
  }
  return endlich ? { min, max, endlich } : { min: null, max: null, endlich: 0 }
}

// Suchtext: klein, ohne Akzente, ß als ss ----

export function normalisieren (s) {
  return s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/ß/g, 'ss')
}

// Wörter für die Tippfehler-Suche, gleich getrennt wie in suche.js
export function woerterTeilen (t) {
  return t.split(/[^a-z0-9\u0080-￿]+/)
}

// 32 Bit: welche Buchstaben vorkommen. Fehlt ein Bit, fehlt der Buchstabe sicher.
export function maske (t) {
  let m = 0
  for (let i = 0; i < t.length; i++) {
    const c = t.charCodeAt(i)
    if (c >= 97 && c <= 122) m |= 1 << (c - 97)
    else if (c >= 48 && c <= 57) m |= 1 << (26 + (c - 48) % 3)
    else m |= 1 << (29 + c % 3)
  }
  return m
}

// Für Zahlen-, Datums- und Zeittexte: je Ziffer 2 Bit, wo sie zuerst steht (0 fehlt, 1 mitten im Wort,
// 2 nach Punkt, Minus oder Leerzeichen, 3 am Anfang), dazu je ein Bit für Punkt, Minus, e und alles andere,
// Bit 28 für Texte aus nur einem Zeichen
export function ziffernKarte (t) {
  let k = t.length === 1 ? 1 << 28 : 0
  for (let i = 0; i < t.length; i++) {
    const c = t.charCodeAt(i)
    if (c >= 48 && c <= 57) {
      const stelle = (c - 48) * 2
      if (((k >>> stelle) & 3) === 0) k |= (i === 0 ? 3 : wortzeichen(t.charCodeAt(i - 1)) ? 1 : 2) << stelle
    } else {
      k |= c === 46 ? 1 << 20 : c === 45 ? 1 << 22 : c === 101 ? 1 << 24 : 1 << 26
    }
  }
  return k
}

// Welche Bits einer ziffernKarte ein Begriff mindestens braucht (Ziffer d: Bit 2d)
export function ziffernBedarf (q) {
  let b = 0
  for (let i = 0; i < q.length; i++) {
    const c = q.charCodeAt(i)
    b |= c >= 48 && c <= 57 ? 1 << ((c - 48) * 2) : c === 46 ? 1 << 20 : c === 45 ? 1 << 22 : c === 101 ? 1 << 24 : 1 << 26
  }
  return b
}

// Je Paar benachbarter Zeichen ein Bit von 31; steckt q in t, hat t alle Bits von q
export function ziffernPaare (t) {
  let m = 0
  let vorher = t.length ? zeichenKlasse(t.charCodeAt(0)) : 0
  for (let i = 1; i < t.length; i++) {
    const jetzt = zeichenKlasse(t.charCodeAt(i))
    m |= 1 << ((vorher * 13 + jetzt) % 31)
    vorher = jetzt
  }
  return m
}

function zeichenKlasse (c) {
  return c >= 48 && c <= 57 ? c - 48 : c === 46 ? 10 : c === 45 ? 11 : 12
}

// Buchstabe oder Ziffer (auch Umlaute); alles andere trennt Wörter
export function wortzeichen (code) {
  return (code >= 97 && code <= 122) || (code >= 48 && code <= 57) || code > 127
}

// Suchindex ----
// Je Spalte alle Suchtexte hintereinander in einem String (alles), getrennt durch \n, und starts[e] = Anfang von Eintrag e;
// zeichen = maske() aller Texte zusammen.
// Text: ein Eintrag je Stufe, dazu Buchstabenmasken (maske) und die Wörter. Zahlen: ein Eintrag je verschiedenem Wert,
// bei Spalten mit fast nur verschiedenen Werten ein Eintrag je Zeile (codes = null), dazu ziffernKarte und ziffernPaare je Eintrag.

const TIPPFEHLER_WOERTER = 300000 // mehr verschiedene Wörter je Spalte: keine Tippfehler-Suche

export function suchindex (spalte) {
  if (!spalte.suchindex) suchindexBauen(spalte, Infinity)
  return spalte.suchindex
}

// Text des Eintrags e
export function eintrag (index, e) {
  return index.alles.slice(index.starts[e], index.starts[e + 1] - 1)
}

// Baut den Index stückweise bis zur Frist; true, wenn er fertig ist
export function suchindexBauen (spalte, frist) {
  if (spalte.suchindex) return true
  const a = spalte.aufbau ?? (spalte.aufbau = aufbauBeginnen(spalte))
  const fertig = a.art === 'text' ? textStuecke(spalte, a, frist) : werteStuecke(spalte, a, frist)
  if (!fertig) return false
  spalte.suchindex = a.art === 'text' ? textIndex(spalte, a) : werteIndex(a)
  delete spalte.aufbau
  return true
}

function aufbauBeginnen (spalte) {
  const text = spalte.typ === 'text' || spalte.typ === 'faktor'
  const m = text ? spalte.stufen.length : spalte.n
  const a = { art: text ? 'text' : 'werte', i: 0, pos: 0, teile: [], starts: new Int32Array(m + 1) }
  if (text) {
    Object.assign(a, { masken: new Uint32Array(m), wortNr: new Map(), woerter: [], paarWort: [], paarStufe: [] })
    a.muster = { nr: new Int32Array(m), nummern: new Map(), liste: [] }
  }
  else if (vieleWerte(spalte)) Object.assign(a, { jeZeile: true, masken: new Uint32Array(m), paare: new Uint32Array(m) })
  else Object.assign(a, { codes: new Int32Array(spalte.n), gesehen: new Map(), e: 0, masken: new Uint32Array(m), paare: new Uint32Array(m) })
  return a
}

function textStuecke (spalte, a, frist) {
  const stufen = spalte.stufen
  while (a.i < stufen.length) {
    const ende = Math.min(stufen.length, a.i + STUECK)
    const stueck = []
    for (let c = a.i; c < ende; c++) {
      const t = normalisieren(stufen[c]).replace(/\n/g, ' ')
      a.starts[c] = a.pos
      a.pos += t.length + 1
      a.masken[c] = maske(t)
      stueck.push(t)
      woerterMerken(a, t, c)
      if (a.muster) musterMerken(a, t, c)
    }
    a.teile.push(stueck.join('\n'))
    a.i = ende
    if (a.i < stufen.length && performance.now() > frist) return false
  }
  return true
}

// Muster: Ziffern durch 0 ersetzt. Ein Begriff ohne Ziffern trifft Wert und Muster an denselben Stellen
// mit denselben Punkten, und viele Werte (text 1, text 2 …) teilen sich ein Muster.
function musterMerken (a, t, stufe) {
  const mu = a.muster
  const m = (a.masken[stufe] & ZIFFERN) ? t.replace(/\d/g, '0') : t
  let nr = mu.nummern.get(m)
  if (nr === undefined) {
    nr = mu.liste.length
    mu.liste.push(m)
    mu.nummern.set(m, nr)
  }
  mu.nr[stufe] = nr
  // Kaum weniger Muster als Werte: lohnt nicht, Speicher sparen
  if (stufe >= 10000 && mu.liste.length > stufe / 2) a.muster = null
}

// Nur Wörter mit Buchstaben: reine Ziffern trifft eine Tippfehler-Suche (ohne Ziffern) nie
function woerterMerken (a, t, stufe) {
  let vorige = -1
  for (const w of woerterTeilen(t)) {
    if (!w || /^\d+$/.test(w)) continue
    let nr = a.wortNr.get(w)
    if (nr === undefined) {
      nr = a.woerter.length
      a.woerter.push(w)
      a.wortNr.set(w, nr)
    }
    if (nr === vorige) continue
    a.paarWort.push(nr)
    a.paarStufe.push(stufe)
    vorige = nr
  }
}

function textIndex (spalte, a) {
  const m = spalte.stufen.length
  a.starts[m] = a.pos
  let zeichen = 0
  for (let c = 0; c < m; c++) zeichen |= a.masken[c]
  const index = { art: 'text', anzahl: m, alles: a.teile.join('\n'), starts: a.starts, codes: spalte.codes, masken: a.masken, zeichen, woerter: null, muster: null }
  const mu = a.muster
  if (mu && mu.liste.length <= m / 2) {
    const starts = new Int32Array(mu.liste.length + 1)
    const masken = new Uint32Array(mu.liste.length)
    let pos = 0
    mu.liste.forEach((t, k) => { starts[k] = pos; pos += t.length + 1; masken[k] = maske(t) })
    starts[mu.liste.length] = pos
    const musterIndex = { art: 'text', anzahl: mu.liste.length, alles: mu.liste.join('\n'), starts, codes: null, masken, zeichen, woerter: null, muster: null }
    index.muster = { index: musterIndex, nr: mu.nr }
  }
  const anzahlWoerter = a.woerter.length
  if (anzahlWoerter <= TIPPFEHLER_WOERTER) {
    // Je Wort die Stufen, in denen es vorkommt (doppelte innerhalb einer Stufe zählen einmal)
    const start = new Int32Array(anzahlWoerter + 1)
    for (const w of a.paarWort) start[w + 1]++
    for (let w = 0; w < anzahlWoerter; w++) start[w + 1] += start[w]
    const ende = start.slice(0, anzahlWoerter)
    const stufenJeWort = new Int32Array(a.paarWort.length)
    const gesehen = new Int32Array(anzahlWoerter).fill(-1)
    for (let k = 0; k < a.paarWort.length; k++) {
      const w = a.paarWort[k]
      const s = a.paarStufe[k]
      if (gesehen[w] === s) continue
      gesehen[w] = s
      stufenJeWort[ende[w]++] = s
    }
    const masken = new Uint32Array(anzahlWoerter)
    const laengen = new Int32Array(anzahlWoerter)
    for (let w = 0; w < anzahlWoerter; w++) {
      masken[w] = maske(a.woerter[w])
      laengen[w] = a.woerter[w].length
    }
    // Stufen von Wort w: stufen[start[w]] bis stufen[ende[w] - 1]
    index.woerter = { liste: a.woerter, masken, laengen, start, ende, stufen: stufenJeWort }
  }
  return index
}

function werteStuecke (spalte, a, frist) {
  const werte = spalte.werte
  const n = spalte.n
  while (a.i < n) {
    const ende = Math.min(n, a.i + STUECK)
    const stueck = []
    for (let r = a.i; r < ende; r++) {
      const na = spalte.istNA(r)
      if (a.jeZeile) {
        // NA: leerer Eintrag, trifft nie
        const t = na ? '' : suchtext(spalte, werte[r])
        a.starts[r] = a.pos
        a.pos += t.length + 1
        a.masken[r] = ziffernKarte(t)
        a.paare[r] = ziffernPaare(t)
        stueck.push(t)
        continue
      }
      if (na) { a.codes[r] = -1; continue }
      const v = werte[r]
      let c = a.gesehen.get(v)
      if (c === undefined) {
        c = a.e++
        const t = suchtext(spalte, v)
        a.starts[c] = a.pos
        a.pos += t.length + 1
        a.masken[c] = ziffernKarte(t)
        a.paare[c] = ziffernPaare(t)
        stueck.push(t)
        a.gesehen.set(v, c)
      }
      a.codes[r] = c
    }
    if (stueck.length) a.teile.push(stueck.join('\n'))
    a.i = ende
    if (a.i < n && performance.now() > frist) return false
  }
  return true
}

function werteIndex (a) {
  const anzahl = a.jeZeile ? a.starts.length - 1 : a.e
  a.starts[anzahl] = a.pos
  const alles = a.teile.join('\n')
  return {
    art: 'werte',
    anzahl,
    alles,
    zeichen: maske(alles),
    starts: a.jeZeile ? a.starts : a.starts.slice(0, anzahl + 1),
    codes: a.jeZeile ? null : a.codes,
    masken: a.jeZeile ? a.masken : a.masken.slice(0, anzahl),
    paare: a.jeZeile ? a.paare : a.paare.slice(0, anzahl),
    woerter: null
  }
}

// Wie angezeigt, damit man findet, was man sieht, aber ohne Tausender und mit Punkt (1234.50 statt 1 234,50).
// Datum als 2024-03-01. Stellen, die die Anzeige weglässt, findet die freie Suche nicht; Vergleiche rechnen genau.
function suchtext (spalte, v) {
  if (spalte.typ === 'logisch') return v ? 'true' : 'false'
  // Inf zeigt die Zelle als „Inf“, auch bei Datum und Zeit; Intl kennt dafür keine Zeit
  if (!Number.isFinite(v)) return v > 0 ? 'inf' : '-inf'
  if (spalte.typ === 'datum' || spalte.typ === 'zeit') return spalte.format(v)
  return spalte.anzeigeSuchtext(v).toLowerCase()
}

// Zahlen mit fast nur verschiedenen Werten: die ersten bis FREI_BIS Werte zusammen durchsucht die freie Suche,
// den Rest nur gezielt (spalte:123). suche.js sagt das in einem Hinweis.
function freieSucheFestlegen (spalten) {
  let summe = 0
  for (const s of spalten) {
    s.freieSuche = true
    if (s.typ === 'text' || s.typ === 'faktor' || !vieleWerte(s)) continue
    summe += s.n
    s.freieSuche = summe <= FREI_BIS
  }
}

// Fast nur verschiedene Werte? Geschätzt aus Doppelten in einer Stichprobe (Geburtstagsproblem).
function vieleWerte (spalte) {
  if (spalte.vieleWerte !== undefined) return spalte.vieleWerte
  const n = spalte.n
  let ergebnis = false
  if (spalte.typ !== 'logisch' && n > 20000) {
    const probe = Math.min(n, 4000)
    const schritt = n / probe
    const gesehen = new Set()
    let gezogen = 0
    for (let i = 0; i < probe; i++) {
      const r = Math.floor(i * schritt)
      if (spalte.istNA(r)) continue
      gezogen++
      gesehen.add(spalte.werte[r])
    }
    const doppelt = gezogen - gesehen.size
    const geschaetzt = doppelt ? gezogen * gezogen / (2 * doppelt) : Infinity
    ergebnis = geschaetzt > n / 4
  }
  spalte.vieleWerte = ergebnis
  return ergebnis
}

// Passt ein Suchbegriff ohne Spalte überhaupt zu dieser Spalte? Wörter suchen nicht in Zahlen.
export function spaltePasst (spalte, q) {
  if (spalte.typ === 'text' || spalte.typ === 'faktor') return true
  if (spalte.typ === 'logisch') return 'true'.startsWith(q) || 'false'.startsWith(q)
  return spalte.freieSuche !== false && /\d/.test(q)
}

// Im Hintergrund vorbereiten, solange niemand tippt, in kleinen Stücken ----
// Reihenfolge: Text (am häufigsten gesucht), Zahlen mit wenigen Werten, Rang für Textspalten, die beim
// ersten Sortieren sonst zu lange bräuchten, zuletzt Zahlen und Zeiten mit fast nur verschiedenen Werten.
// Das Versprechen erfüllt sich, wenn alles fertig ist.

export function suchindexImHintergrund (spalten, { sofort = false } = {}) {
  const text = spalten.filter(s => s.typ === 'text' || s.typ === 'faktor')
  const werte = spalten.filter(s => !(s.typ === 'text' || s.typ === 'faktor'))
  const aufgaben = [
    ...text.map(s => frist => suchindexBauen(s, frist)),
    ...werte.filter(s => !vieleWerte(s)).map(s => frist => suchindexBauen(s, frist)),
    ...text.filter(s => s.typ === 'text' && s.stufen.length > RANG_VORAUS).map(s => frist => rangBauen(s, frist)),
    // Zeitumstellungen vor dem Index: der formatiert jeden Wert in Ortszeit
    ...werte.filter(s => s.typ === 'zeit').map(s => frist => s.vorbereiten(frist)),
    ...werte.filter(s => vieleWerte(s) && s.freieSuche !== false).map(s => frist => suchindexBauen(s, frist))
  ]
  if (sofort) {
    for (const aufgabe of aufgaben) aufgabe(Infinity)
    return Promise.resolve()
  }
  const spaeter = globalThis.requestIdleCallback ?? (f => setTimeout(() => f({ timeRemaining: () => 8 }), 30))
  return new Promise(fertig => {
    const weiter = leerlauf => {
      const frist = performance.now() + Math.min(12, Math.max(4, leerlauf.timeRemaining()))
      while (aufgaben.length && aufgaben[0](frist)) aufgaben.shift()
      if (aufgaben.length) spaeter(weiter)
      else fertig()
    }
    spaeter(weiter)
  })
}

// Sortieren: NA immer ans Ende, Gleichstand nach ursprünglicher Reihenfolge ----

const sammler = new Intl.Collator('de', { numeric: true, sensitivity: 'base' })

// Rang jeder Stufe einer Textspalte, gleiche Texte (für den Sammler) gleicher Rang.
// Im Hintergrund stückweise (Mergesort, dann Ränge vergeben); wird er sofort gebraucht, das schnellere eingebaute sort.
function rangBauen (spalte, frist) {
  if (spalte.rang) return true
  const stufen = spalte.stufen
  const m = stufen.length
  const vergleich = (x, y) => sammler.compare(stufen[x], stufen[y])
  let z = spalte.rangAufbau
  if (!z) {
    const folge = new Int32Array(m)
    for (let i = 0; i < m; i++) folge[i] = i
    z = spalte.rangAufbau = { a: folge, b: new Int32Array(m), breite: 1, links: 0, k: -1, rang: null, vergeben: 0, platz: 0 }
  }
  if (!z.rang) {
    if (frist === Infinity) {
      // Grob vorsortiert braucht das genaue Sortieren danach nur etwa einen Vergleich je Stufe
      const grob = stufen.map(grobSchluessel)
      const folge = Array.from(z.a).sort((x, y) => grob[x] < grob[y] ? -1 : grob[x] > grob[y] ? 1 : x - y)
      z.a = Int32Array.from(folge.sort(vergleich))
    } else if (!mergeSchritte(z, vergleich, frist)) return false
    z.rang = new Float64Array(m)
  }
  // Auch das Vergeben kostet einen Vergleich je Stufe (i, j, k gehören dem Mergesort)
  const { a, rang } = z
  let i = z.vergeben
  let platz = z.platz
  while (i < m) {
    if (i > 0 && vergleich(a[i - 1], a[i]) !== 0) platz = i
    rang[a[i]] = platz
    i++
    if ((i & 4095) === 0 && performance.now() > frist) {
      z.vergeben = i
      z.platz = platz
      return false
    }
  }
  spalte.rang = rang
  delete spalte.rangAufbau
  return true
}

// Klein, ohne Akzente, Zahlen gleich breit: fast dieselbe Reihenfolge wie der Sammler, aber viel billiger
function grobSchluessel (t) {
  let k = t.toLowerCase()
  if (/[^\x00-\x7f]/.test(k)) k = k.normalize('NFD').replace(/[\u0300-\u036f]/g, '')
  return /\d/.test(k) ? k.replace(/\d+/g, d => d.length >= 15 ? d : '000000000000000'.slice(d.length) + d) : k
}

// Dauert das Sortieren spürbar (große Textspalte ohne fertigen Rang)? Dann sagt die Oberfläche vorher Bescheid
export function sortierenDauert (spalten, sortierung) {
  return sortierung.some(({ spalte }) => {
    const s = spalten[spalte]
    return s.typ === 'text' && !s.rang && s.stufen.length > RANG_VORAUS
  })
}

// Stabiler Mergesort von unten, unterbrechbar
function mergeSchritte (z, vergleich, frist) {
  const n = z.a.length
  let zaehler = 0
  while (z.breite < n) {
    while (z.links < n) {
      if (z.k < 0) {
        z.mitte = Math.min(z.links + z.breite, n)
        z.ende = Math.min(z.links + 2 * z.breite, n)
        z.i = z.links; z.j = z.mitte; z.k = z.links
      }
      const { a, b, mitte, ende } = z
      let { i, j, k } = z
      while (k < ende) {
        if (i < mitte && (j >= ende || vergleich(a[i], a[j]) <= 0)) b[k++] = a[i++]
        else b[k++] = a[j++]
        if (++zaehler === 4096) {
          zaehler = 0
          if (performance.now() > frist) { z.i = i; z.j = j; z.k = k; return false }
        }
      }
      z.k = -1
      z.links += 2 * z.breite
    }
    const tausch = z.a
    z.a = z.b
    z.b = tausch
    z.breite *= 2
    z.links = 0
  }
  return true
}

function sortierschluessel (spalte) {
  if (spalte.schluessel) return spalte.schluessel
  const n = spalte.n
  const k = new Float64Array(n)
  if (spalte.typ === 'text') {
    rangBauen(spalte, Infinity)
    const rang = spalte.rang
    for (let r = 0; r < n; r++) k[r] = spalte.codes[r] < 0 ? NaN : rang[spalte.codes[r]]
  } else if (spalte.typ === 'faktor') {
    for (let r = 0; r < n; r++) k[r] = spalte.codes[r] < 0 ? NaN : spalte.codes[r]
  } else if (spalte.typ === 'logisch') {
    for (let r = 0; r < n; r++) k[r] = spalte.werte[r] < 0 ? NaN : spalte.werte[r]
  } else {
    // -0 wie 0, damit sie gleich gelten
    for (let r = 0; r < n; r++) k[r] = spalte.werte[r] + 0
  }
  spalte.schluessel = k
  return k
}

// Fertige Reihenfolge aller Zeilen je Spalte und Richtung; die letzten vier bleiben gemerkt
const reihenfolgen = new Map()

function reihenfolge (spalte, richtung) {
  const schluessel = spalte.index + richtung
  const alt = reihenfolgen.get(schluessel)
  if (alt && alt.spalte === spalte) {
    reihenfolgen.delete(schluessel)
    reihenfolgen.set(schluessel, alt)
    return alt.zeilen
  }
  const zeilen = radixReihenfolge(sortierschluessel(spalte), richtung === 'ab')
  reihenfolgen.set(schluessel, { spalte, zeilen })
  if (reihenfolgen.size > 4) reihenfolgen.delete(reihenfolgen.keys().next().value)
  return zeilen
}

// Stabile Radix-Sortierung über die Bits der Float64-Schlüssel: Gleichstand bleibt in Zeilenfolge, NA am Ende
function radixReihenfolge (k, ab) {
  const n = k.length
  const ergebnis = new Int32Array(n)
  let m = 0
  for (let r = 0; r < n; r++) if (k[r] === k[r]) ergebnis[m++] = r
  let na = m
  for (let r = 0; r < n; r++) if (k[r] !== k[r]) ergebnis[na++] = r

  const f = new Float64Array(1)
  const u = new Uint32Array(f.buffer)
  const H = LE ? 1 : 0
  let hoch = new Uint32Array(m)
  let tief = new Uint32Array(m)
  for (let i = 0; i < m; i++) {
    f[0] = k[ergebnis[i]]
    let h = u[H]
    let l = u[1 - H]
    // Bits so drehen, dass die Reihenfolge der Zahlen die der vorzeichenlosen Bits ist
    if (h & 0x80000000) { h = ~h; l = ~l } else h = h | 0x80000000
    if (ab) { h = ~h; l = ~l }
    hoch[i] = h >>> 0
    tief[i] = l >>> 0
  }
  let zeilen = ergebnis.subarray(0, m)
  let zeilen2 = new Int32Array(m)
  let hoch2 = new Uint32Array(m)
  let tief2 = new Uint32Array(m)
  const zaehler = new Uint32Array(65536)
  for (let durchgang = 0; durchgang < 4; durchgang++) {
    const quelle = durchgang < 2 ? tief : hoch
    const schieben = durchgang % 2 ? 16 : 0
    zaehler.fill(0)
    for (let i = 0; i < m; i++) zaehler[(quelle[i] >>> schieben) & 0xffff]++
    // Alle in einem Topf: nichts zu tun
    if (m === 0 || zaehler[(quelle[0] >>> schieben) & 0xffff] === m) continue
    let summe = 0
    for (let d = 0; d < 65536; d++) { const c = zaehler[d]; zaehler[d] = summe; summe += c }
    for (let i = 0; i < m; i++) {
      const ziel = zaehler[(quelle[i] >>> schieben) & 0xffff]++
      zeilen2[ziel] = zeilen[i]
      hoch2[ziel] = hoch[i]
      tief2[ziel] = tief[i]
    }
    ;[zeilen, zeilen2] = [zeilen2, zeilen]
    ;[hoch, hoch2] = [hoch2, hoch]
    ;[tief, tief2] = [tief2, tief]
  }
  if (zeilen.buffer !== ergebnis.buffer) ergebnis.set(zeilen, 0)
  return ergebnis
}

export function sortieren (spalten, zeilen, sortierung) {
  if (sortierung.length === 1) {
    const s = sortierung[0]
    const alle = reihenfolge(spalten[s.spalte], s.richtung)
    if (zeilen.length === alle.length) return alle.slice()
    // Teilmenge: die fertige Reihenfolge durchsieben, das hält Gleichstände in Zeilenfolge
    const drin = new Uint8Array(alle.length)
    for (let i = 0; i < zeilen.length; i++) drin[zeilen[i]] = 1
    const ergebnis = new Int32Array(zeilen.length)
    let k = 0
    for (let i = 0; i < alle.length && k < ergebnis.length; i++) if (drin[alle[i]]) ergebnis[k++] = alle[i]
    if (k === ergebnis.length) return ergebnis
  }
  const kriterien = sortierung.map(s => ({ k: sortierschluessel(spalten[s.spalte]), r: s.richtung === 'ab' ? -1 : 1 }))
  const ergebnis = zeilen.slice()
  ergebnis.sort((a, b) => {
    for (const { k, r } of kriterien) {
      const x = k[a]
      const y = k[b]
      const xNA = x !== x
      const yNA = y !== y
      if (xNA || yNA) {
        if (xNA && yNA) continue
        return xNA ? 1 : -1
      }
      if (x < y) return -r
      if (x > y) return r
    }
    return a - b
  })
  return ergebnis
}

// Nach Suchtreffern: beste zuerst, sonst wie im Original
export function nachPunkten (zeilen, punkte) {
  const n = zeilen.length
  let aufsteigend = true
  for (let i = 1; i < n && aufsteigend; i++) if (zeilen[i] <= zeilen[i - 1]) aufsteigend = false
  if (!aufsteigend) {
    const reihenfolge = new Int32Array(n)
    for (let i = 0; i < n; i++) reihenfolge[i] = i
    reihenfolge.sort((a, b) => (punkte[b] - punkte[a]) || (zeilen[a] - zeilen[b]))
    return reihenfolge.map(i => zeilen[i])
  }
  // Punkte haben wenige verschiedene Werte: stabil nach Punkten absteigend verteilen
  const werte = new Map()
  for (let i = 0; i < n; i++) werte.set(punkte[i], (werte.get(punkte[i]) ?? 0) + 1)
  const stufen = [...werte.keys()].sort((a, b) => b - a)
  const anfang = new Map()
  let summe = 0
  for (const p of stufen) { anfang.set(p, summe); summe += werte.get(p) }
  const ergebnis = new Int32Array(n)
  if (stufen.length === 1) { ergebnis.set(zeilen); return ergebnis }
  const platz = new Int32Array(stufen.length)
  const nr = new Map(stufen.map((p, i) => [p, i]))
  stufen.forEach((p, i) => { platz[i] = anfang.get(p) })
  for (let i = 0; i < n; i++) ergebnis[platz[nr.get(punkte[i])]++] = zeilen[i]
  return ergebnis
}

// Wertefilter: welche Werte einer Textspalte bleiben ----
// Je Spalte { ohne, codes }: ohne = false behält die Zeilen mit diesen Codes, ohne = true alle anderen. -1 ist NA.
// Gespeichert wird die kürzere Liste, so bleibt sie auch bei 100 000 verschiedenen Werten klein

export function werteFiltern (spalten, zeilen, werte) {
  if (!werte.size) return zeilen
  const pruefen = [...werte].map(([i, f]) => {
    const s = spalten[i]
    // Platz 0 steht für NA
    const behalten = new Uint8Array(s.stufen.length + 1).fill(f.ohne ? 1 : 0)
    for (const c of f.codes) behalten[c + 1] = f.ohne ? 0 : 1
    return { codes: s.codes, behalten }
  })
  const aus = new Int32Array(zeilen.length)
  let k = 0
  for (let i = 0; i < zeilen.length; i++) {
    const r = zeilen[i]
    let bleibt = true
    for (const p of pruefen) if (!p.behalten[p.codes[r] + 1]) { bleibt = false; break }
    if (bleibt) aus[k++] = r
  }
  return aus.slice(0, k)
}

// Hat der Wert mit Code c gerade einen Haken?
export function wertGewaehlt (filter, c) {
  if (!filter) return true
  return filter.ohne ? !filter.codes.has(c) : filter.codes.has(c)
}

// Alle Codes einer Spalte, -1 nur, wenn NA vorkommt
export function alleCodes (spalte) {
  const codes = Array.from({ length: spalte.stufen.length }, (_, c) => c)
  if (verteilungAlle(spalte).na > 0) codes.push(-1)
  return codes
}

// Haken für codes setzen (an) oder wegnehmen. Gibt den neuen Filter zurück, null, wenn wieder alles bleibt
export function werteSetzen (filter, codes, an, alle) {
  let ohne = filter ? filter.ohne : true
  let menge = new Set(filter ? filter.codes : [])
  // ohne: Haken weg heißt in die Liste; nur: Haken dran heißt in die Liste
  for (const c of codes) {
    if (ohne !== an) menge.add(c)
    else menge.delete(c)
  }
  if (menge.size * 2 > alle.length) {
    const rest = new Set()
    for (const c of alle) if (!menge.has(c)) rest.add(c)
    ohne = !ohne
    menge = rest
  }
  if (ohne && menge.size === 0) return null
  return { ohne, codes: menge }
}

// Codes so geordnet, wie die Werteliste sie zeigt: häufigste zuerst, NA am Ende
export function codesOrdnen (spalte, codes) {
  const zaehler = verteilungAlle(spalte).zaehler
  return [...codes].sort((a, b) => {
    if (a < 0 || b < 0) return (a < 0) - (b < 0)
    return zaehler[b] - zaehler[a] || a - b
  })
}

// So geht der Filter an R (dav_tabelle_ki_werte_lesen() in R/dav_tabelle_ki.R): Spaltenname und Werte als Text
export function werteFuerR (spalten, werte) {
  return [...werte].map(([i, f]) => {
    const s = spalten[i]
    const codes = [...f.codes].sort((a, b) => a - b)
    return { spalte: s.name, ohne: f.ohne, werte: codes.filter(c => c >= 0).map(c => s.stufen[c]), na: codes.includes(-1) }
  })
}

// Zusammenfassen: Verteilung für die kleine Grafik im Spaltenkopf ----
// Anteile sind Brüche (0 bis 1); tabelle.js formatiert nur noch.

// Über alle Zeilen, einmal: Bereich, Balken, häufigste Werte, NA
export function verteilungAlle (spalte) {
  if (spalte.verteilungAlle) return spalte.verteilungAlle
  const v = verteilung(spalte, null)
  if (v.art === 'kategorie') {
    const codes = []
    for (let c = 0; c < v.zaehler.length; c++) if (v.zaehler[c] > 0) codes.push(c)
    v.oben = codes.sort((a, b) => v.zaehler[b] - v.zaehler[a] || a - b).slice(0, 5)
  }
  spalte.verteilungAlle = v
  return v
}

// Für eine Auswahl von Zeilen (null heißt alle)
export function verteilung (spalte, zeilen) {
  const n = zeilen ? zeilen.length : spalte.n
  const zeile = zeilen ? i => zeilen[i] : i => i

  if (spalte.typ === 'text' || spalte.typ === 'faktor') {
    const zaehler = new Uint32Array(spalte.stufen.length)
    let na = 0
    for (let i = 0; i < n; i++) {
      const c = spalte.codes[zeile(i)]
      if (c < 0) na++
      else zaehler[c]++
    }
    let verschieden = 0
    let haeufigster = -1
    for (let c = 0; c < zaehler.length; c++) {
      if (zaehler[c] === 0) continue
      verschieden++
      if (haeufigster < 0 || zaehler[c] > zaehler[haeufigster]) haeufigster = c
    }
    const gueltig = n - na
    return {
      art: 'kategorie',
      zaehler,
      verschieden,
      na,
      n,
      gueltig,
      naAnteil: n ? na / n : 0,
      anteil: c => gueltig ? zaehler[c] / gueltig : 0,
      haeufigster,
      haeufigsterAnteil: haeufigster >= 0 ? zaehler[haeufigster] / gueltig : 0,
      alleVerschieden: gueltig > 0 && verschieden === gueltig,
      fastAlleVerschieden: gueltig > 20 && verschieden >= 0.9 * gueltig,
      // Kein Wert deutlich häufiger als der Schnitt
      etwaGleich: verschieden > 1 && haeufigster >= 0 && zaehler[haeufigster] <= 1.2 * gueltig / verschieden
    }
  }

  if (spalte.typ === 'logisch') {
    let ja = 0; let nein = 0; let na = 0
    for (let i = 0; i < n; i++) {
      const w = spalte.werte[zeile(i)]
      if (w < 0) na++
      else if (w) ja++
      else nein++
    }
    return {
      art: 'logisch',
      ja,
      nein,
      na,
      n,
      gueltig: ja + nein,
      jaAnteil: n ? ja / n : 0,
      neinAnteil: n ? nein / n : 0,
      naAnteil: n ? na / n : 0
    }
  }

  // Zahlen: Balken über den Bereich aller Zeilen, damit Auswahl und Ganzes vergleichbar bleiben
  const bereich = spalte.bereich
  const balken = new Uint32Array(BALKEN)
  let na = 0
  let endlich = 0
  const breite = bereich.endlich ? bereich.max - bereich.min : 0
  for (let i = 0; i < n; i++) {
    const v = spalte.werte[zeile(i)]
    if (Number.isNaN(v)) { na++; continue }
    if (!Number.isFinite(v)) continue
    endlich++
    const b = breite > 0 ? Math.min(BALKEN - 1, Math.floor((v - bereich.min) / breite * BALKEN)) : Math.floor(BALKEN / 2)
    balken[b]++
  }
  const tage = !bereich.endlich ? null : spalte.typ === 'zeit' ? breite / 86400 : spalte.typ === 'datum' ? breite : null
  return { art: 'balken', balken, min: bereich.min, max: bereich.max, na, n, endlich, naAnteil: n ? na / n : 0, tage }
}
