// Kopf einer Tabelle aus einer Datei: Titel, bei mehreren Blättern als Umschalter, und die Hinweise zum Blatt.
// Ein anderes Blatt ist eine andere Adresse (?blatt=…): Die Seite lädt neu, R liest das Blatt.

import { normalisieren, zahl } from './daten.js'
import { escape } from './tabelle.js'

const $ = id => document.getElementById(id)
const SUCHE_AB = 8

export function kopfZeigen (daten) {
  document.title = daten.titel
  // Ein langer Titel wie „FZ 8.3 Neuzulassungen … nach Segmenten, Modellreihen …“ bekommt eine eigene Zeile über der Suche
  document.body.classList.toggle('langer-titel', daten.titel.length > 45)
  // Adresse mit Blatt, damit Neuladen, Lesezeichen und jede Anfrage an R dasselbe Blatt meinen
  if (daten.blatt && new URLSearchParams(location.search).get('blatt') !== daten.blatt) {
    history.replaceState(null, '', blattAdresse(daten.blatt))
  }

  const meta = [`${zahl(daten.n)} Zeilen`, `${zahl(daten.spalten.length)} Spalten`, ...daten.hinweise]
  if (daten.blaetter) {
    const nr = daten.blaetter.findIndex(b => b.blatt === daten.blatt)
    meta.unshift(`Blatt ${zahl(nr + 1)} von ${zahl(daten.blaetter.length)}`)
    blattwahlEinrichten(daten)
  } else {
    $('titel').textContent = daten.titel
  }
  $('meta').textContent = meta.join(' · ')
  $('titel').title = `${daten.titel} · ${meta.join(' · ')}`
  if (notizenText(daten.notizen)) notizenEinrichten(daten.notizen)
}

export function kopfOffen () {
  return !$('blattwahl').hidden || !$('notizen').hidden
}

// Esc schließt erst die offene Liste, dann alles andere
export function kopfSchliessen () {
  if (!$('blattwahl').hidden) { blattwahlZeigen(false); return true }
  if (!$('notizen').hidden) { notizenZeigen(false); return true }
  return false
}

function blattAdresse (name) {
  return '?' + new URLSearchParams({ blatt: name })
}

// „FZ 8.1 Neuzulassungen …“: der Name steht schon davor
function ohneName (titel, name) {
  return titel && titel.startsWith(name + ' ') ? titel.slice(name.length + 1) : titel
}

// Blatt wählen ----

function blattwahlEinrichten (daten) {
  const name = daten.blatt
  $('titel').innerHTML = `<button type="button" id="blatt-knopf" class="blatt-knopf" aria-haspopup="dialog" aria-expanded="false" aria-controls="blattwahl">
    <span class="blatt-name">${escape(name)}</span><span class="blatt-titel">${escape(ohneName(daten.titel, name) ?? '')}</span>
    <svg class="pfeil" viewBox="0 0 16 16" aria-hidden="true"><path d="M4 6l4 4 4-4"/></svg>
  </button>`

  const box = $('blattwahl')
  const viele = daten.blaetter.length > SUCHE_AB
  box.innerHTML = `
    <div class="bw-kopf"><span>${zahl(daten.blaetter.length)} Blätter</span></div>
    ${viele ? '<input class="bw-suche" type="search" autocomplete="off" spellcheck="false" placeholder="Blatt suchen" aria-label="Blatt suchen">' : ''}
    <nav class="bw-liste" aria-label="Blätter">${daten.blaetter.map(b => eintrag(b, name)).join('')}</nav>
    <div class="bw-nichts leise" hidden>Kein Blatt passt.</div>`
  const texte = daten.blaetter.map(b => normalisieren(`${b.blatt} ${b.titel ?? ''}`))

  $('blatt-knopf').addEventListener('click', () => blattwahlZeigen(box.hidden))
  box.querySelector('.bw-suche')?.addEventListener('input', e => {
    const q = normalisieren(e.target.value.trim())
    const links = box.querySelectorAll('.bw-eintrag')
    let da = 0
    links.forEach((a, i) => { a.hidden = !texte[i].includes(q); da += !a.hidden })
    box.querySelector('.bw-nichts').hidden = da > 0
  })
  box.addEventListener('keydown', e => listeTasten(e, box))
  document.addEventListener('mousedown', e => {
    if (!box.hidden && !e.target.closest('#blattwahl, #blatt-knopf')) blattwahlZeigen(false)
  })
}

function eintrag (b, aktuell) {
  const titel = b.tabelle === 'keine' ? 'keine Tabelle' : ohneName(b.titel, b.blatt) ?? ''
  const klasse = 'bw-eintrag' + (b.tabelle === 'keine' ? ' bw-leer' : '') + (b.blatt === aktuell ? ' aktuell' : '')
  return `<a class="${klasse}" href="${escape(blattAdresse(b.blatt))}"${b.blatt === aktuell ? ' aria-current="page"' : ''}>
    <span class="bw-name">${escape(b.blatt)}</span><span class="bw-titel">${escape(titel)}</span></a>`
}

function blattwahlZeigen (offen) {
  const box = $('blattwahl')
  if (offen) notizenZeigen(false)
  box.hidden = !offen
  $('blatt-knopf').setAttribute('aria-expanded', String(offen))
  if (!offen) {
    if (box.contains(document.activeElement)) $('blatt-knopf').focus()
    return
  }
  const aktuell = box.querySelector('.aktuell')
  aktuell?.scrollIntoView({ block: 'nearest' })
  ;(box.querySelector('.bw-suche') ?? aktuell ?? box.querySelector('.bw-eintrag'))?.focus()
}

// Pfeile gehen durch die Blätter, aus der Suche nach unten in die Liste; Enter im Suchfeld nimmt den ersten Treffer
function listeTasten (e, box) {
  if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); blattwahlZeigen(false); return }
  const links = [...box.querySelectorAll('.bw-eintrag:not([hidden])')]
  const suche = box.querySelector('.bw-suche')
  if (e.target === suche) {
    if (e.key === 'ArrowDown' && links.length) { e.preventDefault(); links[0].focus() }
    if (e.key === 'Enter' && links.length) { e.preventDefault(); links[0].click() }
    return
  }
  const i = links.indexOf(e.target)
  if (i < 0 || !['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(e.key)) return
  e.preventDefault()
  e.stopPropagation()
  if (e.key === 'ArrowUp' && i === 0 && suche) { suche.focus(); return }
  const neu = { ArrowDown: i + 1, ArrowUp: i - 1, Home: 0, End: links.length - 1 }[e.key]
  links[Math.max(0, Math.min(links.length - 1, neu))].focus()
}

// Hinweise ----

function notizenText (notizen) {
  if (!notizen) return ''
  const teile = []
  if (notizen.hinweise?.length) teile.push(`<ul>${notizen.hinweise.map(h => `<li>${escape(h)}</li>`).join('')}</ul>`)
  if (notizen.zeilenart) teile.push(`<p>${escape(notizen.zeilenart)}</p>`)
  if (notizen.zeichen?.length) teile.push(`<p class="leise">Gelesen: ${notizen.zeichen.map(escape).join(' · ')}</p>`)
  return teile.join('')
}

function notizenEinrichten (notizen) {
  const knopf = document.createElement('button')
  knopf.type = 'button'
  knopf.id = 'notizen-knopf'
  knopf.className = 'meta-knopf'
  knopf.textContent = 'Hinweise'
  knopf.setAttribute('aria-expanded', 'false')
  knopf.setAttribute('aria-controls', 'notizen')
  $('meta').append(' · ', knopf)

  const box = $('notizen')
  box.innerHTML = notizenText(notizen)
  knopf.addEventListener('click', () => notizenZeigen(box.hidden))
  box.addEventListener('keydown', e => { if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); notizenZeigen(false) } })
  document.addEventListener('mousedown', e => {
    if (!box.hidden && !e.target.closest('#notizen, #notizen-knopf')) notizenZeigen(false)
  })
}

function notizenZeigen (offen) {
  const box = $('notizen')
  const knopf = $('notizen-knopf')
  if (!knopf) return
  if (offen && !$('blattwahl').hidden) blattwahlZeigen(false)
  box.hidden = !offen
  knopf.setAttribute('aria-expanded', String(offen))
  if (!offen && box.contains(document.activeElement)) knopf.focus()
}
