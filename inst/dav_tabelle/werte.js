// Werteliste: die Werte einer Textspalte zum Abhaken, direkt unter ihrem Spaltenkopf.
// Was gilt, hält app.js in zustand.werte; hier wird gezeigt und jeder Haken sofort gemeldet.

import { normalisieren, wertGewaehlt, werteSetzen, alleCodes, zahl } from './daten.js'
import { escape } from './tabelle.js'

const ZEIGEN = 300 // höchstens so viele Werte in der Liste, den Rest findet die Suche
const SUCHE_AB = 8 // ab so vielen Werten gibt es ein Suchfeld

let box = null
let offen = null // { spalte, anker, filter, anzahl, reihe, alle, aendern, schliessen, oben }

export function wertelisteOffen () {
  return offen !== null
}

// spalte: Textspalte aus daten.js; anker: ihre Kopfzelle; filter: was jetzt gilt oder null;
// anzahl: verteilung() der Ansicht ohne den Filter dieser Spalte; gefiltert: gilt sonst noch etwas;
// aendern(neu): neuer Filter oder null; schliessen(): danach, etwa um den Fokus zurückzugeben
export function wertelisteOeffnen ({ spalte, anker, filter, anzahl, gefiltert, aendern, schliessen }) {
  if (offen) wertelisteSchliessen({ fokus: false })
  box ??= aufbauen()
  const alle = alleCodes(spalte)
  offen = { spalte, anker, filter, anzahl, alle, aendern, schliessen, reihe: reihenfolge(spalte, anzahl, alle) }

  const viele = alle.length > SUCHE_AB
  const info = `${zahl(spalte.stufen.length)} ${spalte.stufen.length === 1 ? 'Wert' : 'Werte'}${gefiltert ? ' · gezählt in der Ansicht' : ''}`
  box.querySelector('.wl-titel').textContent = spalte.name
  box.querySelector('.wl-info').textContent = info
  box.setAttribute('aria-label', `Werte von ${spalte.name}`)
  const suche = box.querySelector('.wl-suche')
  suche.hidden = !viele
  suche.value = ''
  listeZeigen()
  box.hidden = false
  platzieren()
  anker.querySelector('.sk-filter')?.setAttribute('aria-expanded', 'true')
  ;(viele ? suche : box.querySelector('.wl-liste input'))?.focus()
}

export function wertelisteSchliessen ({ fokus = true } = {}) {
  if (!offen) return
  const { anker, schliessen } = offen
  offen = null
  box.hidden = true
  anker.querySelector('.sk-filter')?.setAttribute('aria-expanded', 'false')
  if (fokus) schliessen?.()
}

// Nach jedem Haken: wie viele Zeilen die Tabelle jetzt zeigt, gleich hier, wo man hinschaut
export function wertelisteStand (text) {
  if (offen) box.querySelector('.wl-stand').textContent = text
}

// Aufbauen ----

function aufbauen () {
  const b = document.createElement('div')
  b.className = 'werteliste'
  b.setAttribute('role', 'dialog')
  b.hidden = true
  b.innerHTML = `
    <div class="wl-kopf">
      <div class="wl-kopftext"><div class="wl-titel"></div><div class="wl-info leise"></div></div>
      <button type="button" class="chip-x" data-wl="zu" title="Schließen (Esc)" aria-label="Werteliste schließen">×</button>
    </div>
    <input class="wl-suche" type="search" autocomplete="off" spellcheck="false" placeholder="Werte suchen" aria-label="Werte suchen">
    <label class="wl-zeile wl-alle"><input type="checkbox"><span class="wl-wert"></span></label>
    <div class="wl-liste" role="group" aria-label="Werte"></div>
    <div class="wl-mehr leise" hidden></div>
    <div class="wl-fuss leise"><span class="wl-stand"></span></div>`
  document.body.append(b)

  b.querySelector('.wl-suche').addEventListener('input', () => listeZeigen())
  b.addEventListener('change', e => {
    const kasten = e.target
    if (!offen || kasten.type !== 'checkbox') return
    if (kasten.closest('.wl-alle')) alleUmschalten()
    else setzen([Number(kasten.dataset.c)], kasten.checked)
  })
  b.addEventListener('click', e => {
    const ziel = e.target.closest('[data-wl]')
    if (!ziel || !offen) return
    if (ziel.dataset.wl === 'zu') wertelisteSchliessen()
    if (ziel.dataset.wl === 'nur') nurDieser(Number(ziel.dataset.c))
  })
  b.addEventListener('keydown', tasten)

  // Klick daneben schließt; der Filterknopf im Kopf schaltet selbst
  document.addEventListener('mousedown', e => {
    if (offen && !b.contains(e.target) && !e.target.closest('.sk-filter, .sk-mini')) wertelisteSchliessen({ fokus: false })
  })
  b.addEventListener('focusout', e => {
    if (offen && e.relatedTarget && !b.contains(e.relatedTarget)) wertelisteSchliessen({ fokus: false })
  })
  // Seitwärts scrollen verschiebt die Spalte; die Liste geht mit. Neue Chips über der Tabelle verschieben sie nicht,
  // sonst träfe der nächste Klick einen anderen Wert
  window.addEventListener('resize', () => { if (offen) platzieren() })
  document.addEventListener('scroll', e => {
    if (offen && e.target instanceof Element && e.target.classList.contains('scroller')) platzieren({ nurSeitlich: true })
  }, true)
  return b
}

function platzieren ({ nurSeitlich = false } = {}) {
  const r = offen.anker.getBoundingClientRect()
  const breite = Math.min(340, innerWidth - 24)
  box.style.width = breite + 'px'
  box.style.left = Math.round(Math.min(Math.max(12, r.left), innerWidth - breite - 12)) + 'px'
  if (nurSeitlich) return
  // Unter dem Kopf; ist dort zu wenig Platz und darüber mehr, über dem Kopf, die Unterkante am Kopf
  const unten = innerHeight - r.bottom - 16
  if (unten < 260 && r.top - 16 > unten) {
    box.style.top = 'auto'
    box.style.bottom = Math.round(innerHeight - r.top + 4) + 'px'
    box.style.maxHeight = Math.round(r.top - 12) + 'px'
    return
  }
  // Notfalls so weit hoch, dass noch eine Handvoll Werte passt
  const oben = Math.max(8, Math.min(r.bottom + 4, innerHeight - 260))
  box.style.bottom = 'auto'
  box.style.top = Math.round(oben) + 'px'
  box.style.maxHeight = Math.round(innerHeight - oben - 12) + 'px'
}

// Liste ----

// Häufigste in der Ansicht zuerst, dann insgesamt; Faktoren in ihrer eigenen Ordnung. NA steht am Ende
function reihenfolge (spalte, anzahl, alle) {
  const codes = alle.filter(c => c >= 0)
  if (spalte.typ === 'text') {
    const gesamt = spalte.verteilungAlle?.zaehler
    codes.sort((a, b) => anzahl.zaehler[b] - anzahl.zaehler[a] || (gesamt ? gesamt[b] - gesamt[a] : 0) || a - b)
  }
  if (alle.includes(-1)) codes.push(-1)
  return codes
}

function wertText (spalte, c) {
  return c < 0 ? 'NA' : spalte.stufen[c]
}

// Trifft die Suche den Wert? Wie in der Suche oben: ohne Groß/klein und Akzente
function treffer () {
  const q = normalisieren(box.querySelector('.wl-suche').value.trim())
  if (!q) return offen.reihe
  const s = offen.spalte
  s.wlTexte ??= s.stufen.map(t => normalisieren(t))
  return offen.reihe.filter(c => (c < 0 ? 'na' : s.wlTexte[c]).includes(q))
}

function listeZeigen () {
  const { spalte, anzahl, filter } = offen
  const liste = treffer()
  offen.treffer = liste
  const zeilen = liste.slice(0, ZEIGEN).map(c => {
    const n = c < 0 ? anzahl.na : anzahl.zaehler[c]
    const text = wertText(spalte, c)
    return `<div class="wl-zeile${n === 0 ? ' wl-null' : ''}">
      <label class="wl-wahl" title="${escape(text)}"><input type="checkbox" data-c="${c}"${wertGewaehlt(filter, c) ? ' checked' : ''}><span class="wl-wert${c < 0 ? ' na' : ''}">${escape(text)}</span></label>
      <button type="button" class="wl-nur" data-wl="nur" data-c="${c}" tabindex="-1" title="Nur „${escape(text)}“ zeigen">nur</button>
      <span class="wl-zahl">${zahl(n)}</span>
    </div>`
  })
  const ziel = box.querySelector('.wl-liste')
  ziel.innerHTML = zeilen.length ? zeilen.join('') : '<div class="wl-nichts leise">Kein Wert passt.</div>'
  ziel.scrollTop = 0
  const mehr = box.querySelector('.wl-mehr')
  mehr.hidden = liste.length <= ZEIGEN
  mehr.textContent = `… und ${zahl(liste.length - ZEIGEN)} weitere; die Suche grenzt sie ein`
  alleZeigen()
}

// Haken an den sichtbaren Kästchen und am Kästchen „Alle“ nachziehen
function hakenZeigen () {
  for (const k of box.querySelectorAll('.wl-liste input')) k.checked = wertGewaehlt(offen.filter, Number(k.dataset.c))
  alleZeigen()
}

function alleZeigen () {
  const ziel = offen.treffer
  const gewaehlt = ziel.reduce((summe, c) => summe + wertGewaehlt(offen.filter, c), 0)
  const kasten = box.querySelector('.wl-alle input')
  kasten.checked = ziel.length > 0 && gewaehlt === ziel.length
  kasten.indeterminate = gewaehlt > 0 && gewaehlt < ziel.length
  kasten.disabled = ziel.length === 0
  const gesucht = ziel !== offen.reihe
  box.querySelector('.wl-alle .wl-wert').textContent = gesucht ? `Alle ${zahl(ziel.length)} Treffer` : 'Alle'
}

// Ändern ----

function setzen (codes, an) {
  offen.filter = werteSetzen(offen.filter, codes, an, offen.alle)
  hakenZeigen()
  offen.aendern(offen.filter)
}

// Ohne Suche: alles oder nichts. Mit Suche: nur die Treffer, wie in Excel
function alleUmschalten () {
  const ziel = offen.treffer
  const alleDran = ziel.every(c => wertGewaehlt(offen.filter, c))
  if (ziel === offen.reihe) {
    offen.filter = alleDran ? { ohne: false, codes: new Set() } : null
    hakenZeigen()
    offen.aendern(offen.filter)
    return
  }
  setzen(ziel, !alleDran)
}

function nurDieser (c) {
  offen.filter = werteSetzen({ ohne: false, codes: new Set() }, [c], true, offen.alle)
  hakenZeigen()
  offen.aendern(offen.filter)
}

// Tastatur: Pfeile gehen durch die Kästchen, aus dem Suchfeld nach unten in die Liste, Esc schließt
function tasten (e) {
  if (e.key === 'Escape') {
    e.preventDefault()
    e.stopPropagation()
    wertelisteSchliessen()
    return
  }
  if (!['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(e.key)) return
  const kaesten = [...box.querySelectorAll('.wl-alle input, .wl-liste input')].filter(k => !k.disabled)
  const suche = box.querySelector('.wl-suche')
  if (e.target === suche) {
    if (e.key === 'ArrowDown' && kaesten.length) { e.preventDefault(); kaesten[0].focus() }
    return
  }
  const i = kaesten.indexOf(e.target)
  if (i < 0) return
  e.preventDefault()
  if (e.key === 'ArrowUp' && i === 0 && !suche.hidden) { suche.focus(); return }
  const neu = { ArrowDown: i + 1, ArrowUp: i - 1, Home: 0, End: kaesten.length - 1 }[e.key]
  kaesten[Math.max(0, Math.min(kaesten.length - 1, neu))].focus()
}
