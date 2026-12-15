// Darstellung: Kopf mit Verteilungen, nur die sichtbaren Zeilen und Spalten im DOM.
// Gerechnet wird in daten.js; hier wird nur noch gezeichnet und formatiert.

import { verteilung, verteilungAlle, typName, zahl } from './daten.js'

const ZEILE = 34
const KOPF = 88
const MAX_HOEHE = 12e6 // Browser scrollen nicht beliebig weit; darüber wird die Scrollstrecke gestaucht
const VORLAUF = 8
const RAND = 240
const MIN_BREITE = 48

let schrift = 'sans-serif'

export class Tabelle {
  constructor (rahmen, daten, aktionen) {
    this.daten = daten
    this.spalten = daten.spalten
    this.aktionen = aktionen
    this.zeilen = new Int32Array(0)
    this.gefiltert = false
    this.gewaehlt = -1
    this.cursor = -1 // Zeile für die Tastatur (id)
    this.cursorPos = -1
    this.gezogen = false
    this.version = 0
    this.verteilungRunde = 0
    schrift = getComputedStyle(document.body).fontFamily
    this.grund = this.spalten.map(s => this.spaltenbreite(s))
    this.manuell = new Set()
    this.breiten = this.grund.slice()
    this.nrBreite = Math.round(Math.max(48, String(daten.n).length * 8 + 26))
    this.zeilenart = zeilenartKlassen(daten)
    this.versatzBerechnen()
    this.aufbauen(rahmen)
    this.breitenVerteilen()
  }

  // Ist Platz übrig, bekommen die Spalten ihn anteilig, Text doppelt so viel wie Zahlen
  breitenVerteilen () {
    const frei = this.scroller.clientWidth - 1 - this.nrBreite - this.grund.reduce((a, b) => a + b, 0)
    const gewicht = this.spalten.map((s, i) => this.manuell.has(i) ? 0 : (s.typ === 'text' || s.typ === 'faktor' ? 2 : 1) * this.grund[i])
    const summe = gewicht.reduce((a, b) => a + b, 0)
    const neu = this.grund.map((g, i) => this.manuell.has(i) ? this.breiten[i] : Math.floor(g + (frei > 0 && summe ? Math.min(g * 1.5, frei * gewicht[i] / summe) : 0)))
    if (neu.every((b, i) => b === this.breiten[i])) return
    this.breiten = neu
    this.layoutAnwenden()
  }

  layoutAnwenden () {
    this.versatzBerechnen()
    this.kopfZellen.forEach((z, k) => { z.style.left = this.x[k] + 'px'; z.style.width = this.breiten[k] + 'px' })
    this.kopf.style.width = this.gesamtBreite + 'px'
    this.version++
    this.verteilungPlanen()
    this.render()
  }

  // Aufbau ----

  aufbauen (rahmen) {
    rahmen.innerHTML = ''
    this.scroller = element('div', 'scroller')
    this.scroller.tabIndex = 0
    this.scroller.setAttribute('role', 'grid')
    this.scroller.setAttribute('aria-label', this.daten.titel)
    this.scroller.setAttribute('aria-colcount', String(this.spalten.length + 1))
    this.kopf = element('div', 'kopf')
    this.kopf.setAttribute('role', 'row')
    this.kopf.setAttribute('aria-rowindex', '1')
    this.koerper = element('div', 'koerper')
    this.koerper.setAttribute('role', 'rowgroup')
    this.leer = element('div', 'leer')
    this.leer.hidden = true
    this.scroller.append(this.kopf, this.koerper)
    rahmen.append(this.scroller, this.leer)
    // Zeilen-Elemente; Element k zeigt immer eine Position mit pos % Anzahl === k
    this.pool = []
    this.poolSchluessel = []

    this.kopfBauen()
    this.scroller.addEventListener('scroll', () => this.planen(), { passive: true })
    this.scroller.addEventListener('mousedown', () => this.scroller.classList.remove('tastatur'))
    new ResizeObserver(() => { if (this.kopfZellen) this.breitenVerteilen(); this.planen() }).observe(this.scroller)
    this.koerper.addEventListener('click', e => {
      if (window.getSelection()?.toString()) return
      const zeile = e.target.closest('.zeile')
      if (zeile) this.aktionen.zeileWaehlen(Number(zeile.dataset.id))
    })
  }

  kopfBauen () {
    let html = `<div class="ecke" role="columnheader" aria-colindex="1" style="width:${this.nrBreite}px"><span aria-hidden="true">#</span><span class="nur-sr">Zeile</span></div>`
    this.spalten.forEach((s, i) => {
      const alle = verteilungAlle(s)
      const na = alle.na > 0 ? `<span class="sk-na">${prozent(alle.naAnteil)} NA</span>` : ''
      // Textspalten: Werte zum Abhaken (werte.js)
      const filter = textSpalte(s)
        ? `<button type="button" class="sk-filter" aria-haspopup="dialog" aria-expanded="false" title="Werte auswählen" aria-label="Werte von ${escape(s.name)} auswählen"><svg viewBox="0 0 16 16" aria-hidden="true"><path d="M2.5 3.5h11l-4.3 5.1v3.8l-2.4 1.3V8.6z"/></svg></button>`
        : ''
      html += `<div class="sk${s.rechts ? ' r' : ''}${filter ? ' mit-filter' : ''}" role="columnheader" aria-colindex="${i + 2}" data-i="${i}" style="left:${this.x[i]}px;width:${this.breiten[i]}px">
        <button type="button" class="sk-name" title="${escape(s.name)} · Klick sortiert, mit Shift nach mehreren Spalten">
          <span class="sk-text">${escape(s.name)}</span><span class="sk-pfeil"></span>
        </button>${filter}
        <div class="sk-typ"><span class="sk-art">${escape(typText(s))}</span>${na}</div>
        <div class="sk-mini"${filter ? ' title="Klick zeigt die Werte zum Auswählen"' : ''}></div>
        <div class="sk-griff" aria-hidden="true" title="Breite ziehen, Doppelklick passt sie an"></div>
      </div>`
    })
    this.kopf.innerHTML = html
    this.kopf.style.width = this.gesamtBreite + 'px'
    this.kopfZellen = Array.from(this.kopf.querySelectorAll('.sk'))

    this.kopf.addEventListener('click', e => {
      // Das Loslassen nach dem Ziehen ist kein Klick zum Sortieren
      if (this.gezogen) { this.gezogen = false; return }
      const zelle = e.target.closest('.sk')
      if (!zelle || e.target.closest('.sk-griff')) return
      const i = Number(zelle.dataset.i)
      // Filterknopf und die Verteilung einer Textspalte öffnen die Werte, alles andere sortiert
      if (e.target.closest('.sk-filter') || (e.target.closest('.sk-mini') && textSpalte(this.spalten[i]))) {
        this.aktionen.werteOeffnen(i)
        return
      }
      this.aktionen.sortieren(i, e.shiftKey)
    })
    this.kopf.addEventListener('mousedown', e => {
      this.gezogen = false
      const griff = e.target.closest('.sk-griff')
      if (griff) this.breiteZiehen(e, Number(griff.parentElement.dataset.i))
    })
    this.kopf.addEventListener('dblclick', e => {
      const griff = e.target.closest('.sk-griff')
      if (!griff) return
      const i = Number(griff.parentElement.dataset.i)
      this.manuell.delete(i)
      this.breiten[i] = this.grund[i]
      this.layoutAnwenden()
      this.breitenVerteilen()
    })
  }

  // Spaltenbreite aus Name, Typzeile, Achse und bis zu 300 Werten, gemessen statt geschätzt
  spaltenbreite (s) {
    const name = textBreite(s.name, `600 13px ${schrift}`) + 40
    const typ = textBreite(typZeile(s), `11px ${schrift}`) + 26
    const achse = achsenBreite(s) + 22
    const font = `13.5px ${schrift}`
    let inhalt = 0
    const n = s.n
    const schritt = Math.max(1, Math.floor(n / 300))
    for (let r = 0; r < n; r += schritt) {
      const t = s.text(r)
      if (t) inhalt = Math.max(inhalt, textBreite(t.length > 80 ? t.slice(0, 80) : t, font))
    }
    if (s.typ === 'logisch') inhalt = 52
    const min = s.typ === 'text' || s.typ === 'faktor' ? 96 : 76
    return Math.ceil(Math.min(380, Math.max(min, name, typ, achse, inhalt + 28)))
  }

  versatzBerechnen () {
    this.x = new Float64Array(this.spalten.length)
    let x = this.nrBreite
    for (let i = 0; i < this.spalten.length; i++) { this.x[i] = x; x += this.breiten[i] }
    this.gesamtBreite = x
  }

  breiteZiehen (e, i) {
    e.preventDefault()
    const start = e.clientX
    const alt = this.breiten[i]
    document.body.classList.add('zieht')
    const bewegen = m => {
      if (m.clientX !== start) this.gezogen = true
      this.breiteSetzen(i, Math.max(MIN_BREITE, alt + m.clientX - start))
    }
    const loslassen = () => {
      // Der Klick zum Loslassen kommt gleich danach, wenn überhaupt; später gilt wieder jeder Klick
      setTimeout(() => { this.gezogen = false }, 0)
      document.body.classList.remove('zieht')
      window.removeEventListener('mousemove', bewegen)
      window.removeEventListener('mouseup', loslassen)
    }
    window.addEventListener('mousemove', bewegen)
    window.addEventListener('mouseup', loslassen)
  }

  breiteSetzen (i, breite) {
    this.manuell.add(i)
    this.breiten[i] = Math.round(breite)
    this.versatzBerechnen()
    this.kopfZellen.forEach((z, k) => { z.style.left = this.x[k] + 'px'; z.style.width = this.breiten[k] + 'px' })
    this.kopf.style.width = this.gesamtBreite + 'px'
    this.verteilungZeichnen(i)
    this.version++
    this.render()
  }

  // Daten setzen ----

  setzen (zeilen, { oben = true, gefiltert = false } = {}) {
    this.zeilen = zeilen
    this.gefiltert = gefiltert
    this.cursorPos = -1
    this.version++
    this.scroller.setAttribute('aria-rowcount', String(zeilen.length + 1))
    if (oben) this.scroller.scrollTop = 0
    this.leer.hidden = zeilen.length > 0
    this.render()
    // Erst jetzt steht fest, ob ein Scrollbalken Platz braucht
    this.breitenVerteilen()
    this.verteilungPlanen()
  }

  sortierungZeigen (sortierung) {
    this.kopfZellen.forEach((z, i) => {
      const platz = sortierung.findIndex(s => s.spalte === i)
      const pfeil = z.querySelector('.sk-pfeil')
      z.classList.toggle('sortiert', platz >= 0)
      // aria-sort nur an der ersten Sortierspalte
      if (platz === 0) z.setAttribute('aria-sort', sortierung[0].richtung === 'ab' ? 'descending' : 'ascending')
      else z.removeAttribute('aria-sort')
      if (platz < 0) { pfeil.textContent = ''; return }
      pfeil.textContent = (sortierung[platz].richtung === 'ab' ? '↓' : '↑') + (sortierung.length > 1 ? platz + 1 : '')
    })
  }

  // Spalten mit Wertefilter: Knopf in Akzentfarbe, auch ohne Maus darüber
  filterZeigen (werte) {
    this.kopfZellen.forEach((z, i) => {
      const knopf = z.querySelector('.sk-filter')
      if (!knopf) return
      z.classList.toggle('gefiltert', werte.has(i))
      knopf.setAttribute('aria-label', `Werte von ${this.spalten[i].name} auswählen${werte.has(i) ? ', Filter aktiv' : ''}`)
    })
  }

  // Spalte seitwärts ins Bild holen; links liegt die feste Spalte mit den Zeilennummern
  spalteZeigen (i) {
    const s = this.scroller
    const links = this.x[i] - this.nrBreite
    const rechts = this.x[i] + this.breiten[i]
    if (links < s.scrollLeft) s.scrollLeft = links
    else if (rechts > s.scrollLeft + s.clientWidth) s.scrollLeft = Math.min(links, rechts - s.clientWidth)
  }

  leerZeigen (html) {
    this.leer.innerHTML = html
  }

  waehlen (id) {
    this.gewaehlt = id
    if (id >= 0) { this.cursor = id; this.cursorPos = -1 }
    this.version++
    this.render()
  }

  // Zeile ins Bild holen, falls sie außerhalb liegt
  zeigen (id) {
    this.zeigenPos(this.position(id))
  }

  zeigenPos (pos) {
    if (pos < 0) return
    const hoehe = this.scroller.clientHeight - KOPF
    const faktor = this.faktor(hoehe)
    const oben = this.scroller.scrollTop * faktor
    const y = pos * ZEILE
    if (y < oben) this.scroller.scrollTop = y / faktor
    else if (y + ZEILE > oben + hoehe) this.scroller.scrollTop = (y + ZEILE - hoehe) / faktor
  }

  position (id) {
    if (id < 0) return -1
    if (this.cursorPos >= 0 && this.zeilen[this.cursorPos] === id) return this.cursorPos
    return this.zeilen.indexOf(id)
  }

  // Tastatur: Zeilen-Cursor bewegen; Infinity springt ans Ende
  cursorBewegen (schritt) {
    const n = this.zeilen.length
    if (!n) return
    let pos = this.position(this.cursor)
    if (pos < 0) {
      const hoehe = Math.max(0, this.scroller.clientHeight - KOPF)
      pos = Math.min(n - 1, Math.ceil(this.scroller.scrollTop * this.faktor(hoehe) / ZEILE))
      if (Math.abs(schritt) === Infinity) pos = schritt > 0 ? n - 1 : 0
    } else {
      pos = Math.max(0, Math.min(n - 1, pos + schritt))
    }
    this.cursor = this.zeilen[pos]
    this.cursorPos = pos
    this.scroller.classList.add('tastatur')
    this.version++
    this.zeigenPos(pos)
    this.render()
  }

  seite () {
    return Math.max(1, Math.floor((this.scroller.clientHeight - KOPF) / ZEILE) - 1)
  }

  // Zeichnen ----

  planen () {
    if (this.geplant) return
    this.geplant = true
    requestAnimationFrame(() => this.render())
  }

  faktor (hoehe) {
    const gesamt = this.zeilen.length * ZEILE
    return gesamt > MAX_HOEHE ? (gesamt - hoehe) / Math.max(1, MAX_HOEHE - hoehe) : 1
  }

  render () {
    this.geplant = false
    const n = this.zeilen.length
    const hoehe = Math.max(0, this.scroller.clientHeight - KOPF)
    const gesamt = n * ZEILE
    this.koerper.style.height = Math.min(gesamt, MAX_HOEHE) + 'px'
    this.koerper.style.width = this.gesamtBreite + 'px'

    const top = this.scroller.scrollTop
    const virtuell = top * this.faktor(hoehe)
    const erste = Math.max(0, Math.floor(virtuell / ZEILE) - VORLAUF)
    const letzte = Math.min(n, Math.ceil((virtuell + hoehe) / ZEILE) + VORLAUF)
    const [c0, c1] = this.sichtbareSpalten(this.scroller.scrollLeft - RAND, this.scroller.scrollLeft + this.scroller.clientWidth + RAND)

    // Der Pool wächst nur; so bleibt eine Zeile beim Scrollen in ihrem Element und wird nicht neu gebaut
    const anzahl = Math.max(0, letzte - erste)
    while (this.pool.length < anzahl) {
      const z = element('div', 'zeile')
      z.setAttribute('role', 'row')
      this.koerper.append(z)
      this.pool.push(z)
      this.poolSchluessel.push('')
    }
    const P = this.pool.length
    if (!this.benutzt || this.benutzt.length !== P) this.benutzt = new Uint8Array(P)
    const benutzt = this.benutzt
    benutzt.fill(0)
    let cursorDa = false
    for (let pos = erste; pos < letzte; pos++) {
      const k = pos % P
      const z = this.pool[k]
      const id = this.zeilen[pos]
      benutzt[k] = 1
      if (z.hidden) z.hidden = false
      z.style.transform = `translateY(${pos * ZEILE - virtuell + top}px)`
      if (id === this.cursor) cursorDa = true
      const schluessel = `${id}|${pos}|${c0}|${c1}|${this.version}`
      if (this.poolSchluessel[k] === schluessel) continue
      this.poolSchluessel[k] = schluessel
      z.dataset.id = id
      z.className = 'zeile' + (pos % 2 ? ' zwei' : '') + (id === this.gewaehlt ? ' gewaehlt' : '') + (id === this.cursor ? ' cursor' : '') +
        (this.zeilenart ? this.zeilenart(id) : '')
      z.setAttribute('aria-rowindex', String(pos + 2))
      if (id === this.cursor) { z.id = 'cursor-zeile'; z.setAttribute('aria-selected', 'true') } else if (z.id) { z.removeAttribute('id'); z.removeAttribute('aria-selected') }
      z.style.width = this.gesamtBreite + 'px'
      z.innerHTML = this.zeileHtml(id, c0, c1)
    }
    for (let k = 0; k < P; k++) if (!benutzt[k] && !this.pool[k].hidden) this.pool[k].hidden = true
    if (cursorDa) this.scroller.setAttribute('aria-activedescendant', 'cursor-zeile')
    else this.scroller.removeAttribute('aria-activedescendant')
  }

  sichtbareSpalten (links, rechts) {
    const x = this.x
    let c0 = 0
    while (c0 < x.length - 1 && x[c0] + this.breiten[c0] < links) c0++
    let c1 = c0
    while (c1 < x.length && x[c1] < rechts) c1++
    return [c0, c1]
  }

  zeileHtml (id, c0, c1) {
    let html = `<div class="nr" role="rowheader" aria-colindex="1" style="width:${this.nrBreite}px">${zahl(id + 1)}</div>`
    const { markieren, trifft } = this.aktionen
    for (let c = c0; c < c1; c++) {
      const s = this.spalten[c]
      const t = s.text(id)
      let klasse = s.rechts ? 'z r' : 'z'
      let inhalt
      if (t === null) {
        inhalt = '<span class="na">NA</span>'
      } else if (t === 'NaN' && s.istNA(id)) {
        inhalt = '<span class="na">NaN</span>'
      } else if (s.typ === 'logisch') {
        inhalt = `<span class="lg ${t === 'TRUE' ? 'ja' : 'nein'}">${t}</span>`
        if (trifft(s, id)) klasse += ' treffer'
      } else if (s.typ === 'text' || s.typ === 'faktor') {
        const kurz = t.length > 300 ? t.slice(0, 300) + '…' : t
        inhalt = markieren(s, kurz) ?? escape(kurz)
      } else {
        inhalt = escape(t)
        if (trifft(s, id)) klasse += ' treffer'
      }
      // Gerundete Zahlen: der volle Wert im Tooltip; lange Texte ganz
      let titel = ''
      if (t !== null && s.gerundet) {
        const genau = s.textGenau(id)
        if (genau !== t) titel = genau
      } else if (t !== null && t.length > 24) {
        titel = t.length > 1000 ? t.slice(0, 1000) + '…' : t
      }
      html += `<div class="${klasse}" role="gridcell" aria-colindex="${c + 2}" style="left:${this.x[c]}px;width:${this.breiten[c]}px"${titel ? ` title="${escape(titel)}"` : ''}>${inhalt}</div>`
    }
    return html
  }

  // Verteilungen im Kopf: alle Zeilen hell, die gezeigten in Farbe ----

  verteilungPlanen () {
    clearTimeout(this.verteilungUhr)
    const runde = ++this.verteilungRunde
    // In Häppchen, damit Tippen und Scrollen flüssig bleiben
    let i = 0
    const schritt = () => {
      if (runde !== this.verteilungRunde) return
      const ende = Math.min(this.spalten.length, i + 6)
      for (; i < ende; i++) this.verteilungZeichnen(i)
      if (i < this.spalten.length) this.verteilungUhr = setTimeout(schritt, 0)
    }
    this.verteilungUhr = setTimeout(schritt, 30)
  }

  verteilungZeichnen (i) {
    const s = this.spalten[i]
    const alle = verteilungAlle(s)
    const jetzt = this.gefiltert ? verteilung(s, this.zeilen) : alle
    const ziel = this.kopfZellen[i].querySelector('.sk-mini')
    ziel.innerHTML = miniGrafik(s, alle, jetzt, this.gefiltert, this.breiten[i] - 22)
  }
}

// Amtliche Tabellen: Summen, darunter-Zeilen und Mittelwerte sehen anders aus als Einzelwerte ----

const ART_KLASSE = { Summe: ' summe', darunter: ' darunter', Mittelwert: ' mittel' }

function zeilenartKlassen (daten) {
  if (!daten.notizen?.zeilenart) return null
  const s = daten.spalten.find(s => s.name === 'zeilenart' && s.typ === 'text')
  if (!s) return null
  const klasse = s.stufen.map(t => ART_KLASSE[t] ?? '')
  return id => s.codes[id] < 0 ? '' : klasse[s.codes[id]]
}

// Kopfzeile unter dem Namen ----

export function textSpalte (s) {
  return s.typ === 'text' || s.typ === 'faktor'
}

// zahl · km, zeitpunkt · Europe/Vienna
export function typText (s) {
  const zusatz = s.typ === 'zeit' ? s.tz : s.einheit
  return zusatz ? `${typName[s.typ]} · ${zusatz}` : typName[s.typ]
}

function typZeile (s) {
  const alle = verteilungAlle(s)
  return alle.na > 0 ? `${typText(s)} · ${prozent(alle.naAnteil)} NA` : typText(s)
}

// Kleine Grafiken ----

function miniGrafik (s, alle, jetzt, gefiltert, breite) {
  breite = Math.max(24, breite)
  if (alle.art === 'balken') return balkenGrafik(s, alle, jetzt, gefiltert, breite)
  if (alle.art === 'logisch') return logischGrafik(alle, jetzt, breite)
  return kategorieGrafik(s, alle, jetzt, gefiltert, breite)
}

function balkenGrafik (s, alle, jetzt, gefiltert, breite) {
  if (alle.endlich === 0) {
    const text = alle.n === 0 ? 'keine Zeilen' : alle.na === alle.n ? 'nur NA' : 'keine endlichen Werte'
    return `<div class="mini-text">${text}</div>`
  }
  const h = 22
  const k = alle.balken.length
  const w = breite / k
  const maxAlle = Math.max(1, ...alle.balken)
  const maxJetzt = Math.max(1, ...jetzt.balken)
  let svg = ''
  for (let b = 0; b < k; b++) {
    const x = (b * w).toFixed(1)
    const bw = Math.max(1, w - 1).toFixed(1)
    if (alle.balken[b]) {
      const ha = Math.max(1.5, alle.balken[b] / maxAlle * h)
      svg += `<rect class="${gefiltert ? 'm-alle' : 'm-voll'}" x="${x}" y="${(h - ha).toFixed(1)}" width="${bw}" height="${ha.toFixed(1)}"/>`
    }
    if (gefiltert && jetzt.balken[b]) {
      const hj = Math.max(1.5, jetzt.balken[b] / maxJetzt * h)
      svg += `<rect class="m-jetzt" x="${x}" y="${(h - hj).toFixed(1)}" width="${bw}" height="${hj.toFixed(1)}"/>`
    }
  }
  const voll = v => s.typ === 'zeit' ? s.format(v) : s.achse(v)
  const titel = alle.min === alle.max ? voll(alle.min) : `${voll(alle.min)} bis ${voll(alle.max)}${s.typ === 'zeit' && s.tz ? ` (${s.tz})` : ''}`
  return `<svg width="${breite}" height="${h}" viewBox="0 0 ${breite} ${h}" aria-hidden="true"><title>${escape(titel)}</title>${svg}</svg>` +
    achseHtml(s, alle, breite)
}

// Beschriftung unter den Balken: so genau, wie die Spanne es braucht; passt sie nicht, lieber keine als zusammengeklebte Zahlen
function achseHtml (s, alle, breite) {
  for (const [a, b] of achsenTexte(s, alle)) {
    if (achsePlatz(a, b) > breite) continue
    if (a === b) return `<div class="mini-achse mitte"><span>${escape(a)}</span></div>`
    return `<div class="mini-achse"><span>${escape(a)}</span><span>${escape(b)}</span></div>`
  }
  return '<div class="mini-achse"></div>'
}

// SVG-Breite für die Beschriftung. +1: die Achse endet 1 px vor dem SVG wie der letzte Balken; 2,5 %: Canvas misst ohne cv11/ss01, 6 und 9 sind im DOM breiter
function achsePlatz (a, b) {
  const font = `10px ${schrift}`
  if (a === b) return textBreite(a, font) * 1.025 + 1
  return (textBreite(a, font) + textBreite(b, font)) * 1.025 + 8 + 1
}

// 2024-03-01 14:05:00 zerlegt; Jahre wie -1234 oder 318857 haben nicht immer vier Ziffern. Sonst bleibt der Text
function datumTeile (text) {
  const m = /^(-?\d+)-(\d\d-\d\d)(?: (\d\d:\d\d)(:\d\d))?/.exec(text)
  if (!m) return { jahr: text, tag: text, minute: text, sekunde: text }
  return { jahr: m[1], tag: `${m[1]}-${m[2]}`, minute: m[3] ?? text, sekunde: m[3] ? m[3] + m[4] : text }
}

export function achsenTexte (s, alle) {
  const { min, max, tage } = alle
  if (s.typ === 'datum') {
    const a = s.achse(min)
    const b = s.achse(max)
    const jahre = [datumTeile(a).jahr, datumTeile(b).jahr]
    return tage > 730 ? [jahre] : [[a, b], jahre]
  }
  if (s.typ === 'zeit') {
    // format() rechnet in der Zeitzone der Spalte: 2024-03-01 14:05:00
    const a = datumTeile(s.format(min))
    const b = datumTeile(s.format(max))
    const jahre = [a.jahr, b.jahr]
    if (tage > 730) return [jahre]
    if (tage >= 2) return [[a.tag, b.tag], jahre]
    if (tage * 1440 >= 2) return [[a.minute, b.minute]]
    return [[a.sekunde, b.sekunde]]
  }
  return [[s.achse(min), s.achse(max)]]
}

// Platz für die knappste Beschriftung der Achse
function achsenBreite (s) {
  const alle = verteilungAlle(s)
  if (alle.art !== 'balken' || !alle.endlich) return 0
  const versuche = achsenTexte(s, alle)
  return achsePlatz(...versuche[versuche.length - 1])
}

function kategorieGrafik (s, alle, jetzt, gefiltert, breite) {
  let x = 0
  let rects = ''
  alle.oben.slice(0, 4).forEach((c, k) => {
    const anteil = jetzt.anteil(c)
    const w = anteil * breite
    if (w > 0) rects += `<rect class="m-kat k${k}" x="${x.toFixed(1)}" y="0" width="${Math.max(0.5, w - 1).toFixed(1)}" height="6"><title>${escape(s.stufen[c])}: ${prozent(anteil)}</title></rect>`
    x += w
  })
  if (x < breite && jetzt.gueltig) rects += `<rect class="m-rest" x="${x.toFixed(1)}" y="0" width="${(breite - x).toFixed(1)}" height="6"/>`
  return `<svg width="${breite}" height="6" viewBox="0 0 ${breite} 6" aria-hidden="true">${rects}</svg><div class="mini-text">${escape(kategorieText(s, alle, jetzt, gefiltert))}</div>`
}

function kategorieText (s, alle, jetzt, gefiltert) {
  if (alle.n === 0) return 'keine Zeilen'
  if (alle.verschieden === 0) return 'nur NA'
  if (alle.verschieden === 1) return `nur „${s.stufen[alle.haeufigster]}“`
  if (gefiltert) return `${zahl(jetzt.verschieden)} von ${zahl(alle.verschieden)} Werten`
  if (alle.alleVerschieden) return `alle ${zahl(alle.verschieden)} verschieden`
  if (alle.fastAlleVerschieden) return `${zahl(alle.verschieden)} Werte, fast alle verschieden`
  if (alle.etwaGleich) return `${zahl(alle.verschieden)} Werte, etwa gleich häufig`
  return `${zahl(alle.verschieden)} Werte · ${s.stufen[alle.haeufigster]} ${prozent(alle.haeufigsterAnteil)}`
}

function logischGrafik (alle, jetzt, breite) {
  const wJa = jetzt.jaAnteil * breite
  const wNein = jetzt.neinAnteil * breite
  const svg = `<rect class="m-ja" x="0" y="0" width="${wJa.toFixed(1)}" height="6"/>` +
    `<rect class="m-nein" x="${wJa.toFixed(1)}" y="0" width="${wNein.toFixed(1)}" height="6"/>` +
    `<rect class="m-rest" x="${(wJa + wNein).toFixed(1)}" y="0" width="${Math.max(0, breite - wJa - wNein).toFixed(1)}" height="6"/>`
  let text
  if (alle.n === 0 || jetzt.n === 0) text = 'keine Zeilen'
  else if (jetzt.gueltig === 0) text = 'nur NA'
  else text = `${prozent(jetzt.jaAnteil)} TRUE`
  return `<svg width="${breite}" height="6" viewBox="0 0 ${breite} 6" aria-hidden="true">${svg}</svg><div class="mini-text">${text}</div>`
}

// Helfer ----

// Ganz knapp an 0 oder 100 % nicht auf 0 oder 100 runden, sonst sähe es nach „keine“ oder „alle“ aus
export function prozent (x) {
  if (x > 0 && x < 0.01) return '<1 %'
  if (x < 1 && x > 0.99) return '>99 %'
  return Math.round(x * 100) + ' %'
}

let messer
let messerFont = ''
function textBreite (text, font) {
  messer ??= document.createElement('canvas').getContext('2d')
  if (messerFont !== font) { messer.font = font; messerFont = font }
  return messer.measureText(text).width
}

function element (tag, klasse) {
  const e = document.createElement(tag)
  e.className = klasse
  return e
}

const ERSATZ = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }
export function escape (t) {
  return String(t).replace(/[&<>"']/g, c => ERSATZ[c])
}
