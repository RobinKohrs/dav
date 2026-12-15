// Zusammenspiel: Eingabe, Suche, KI-Filter, Sortierung, Zeilenansicht und Rückmeldung an R.
// Laden und Umrechnen der Werte steht in daten.js, Suchen in suche.js, Zeichnen in tabelle.js.

import { adresse, datenLaden, sortieren, sortierenDauert, nachPunkten, suchindexImHintergrund, kiZeilen, auswertungLesen, auswertungWert, auswertungTsv, spanne, verteilung, verteilungAlle, werteFiltern, werteFuerR, codesOrdnen, zahl } from './daten.js'
import { anfrageLesen, suchen, zelleMarkieren, zelleTrifft } from './suche.js'
import { Tabelle, escape, typText } from './tabelle.js'
import { wertelisteOeffnen, wertelisteSchliessen, wertelisteOffen, wertelisteStand } from './werte.js'
import { kopfZeigen, kopfSchliessen } from './blaetter.js'

const $ = id => document.getElementById(id)
const eingabe = $('eingabe')
const LE = new Uint8Array(new Uint32Array([1]).buffer)[0] === 1

const zustand = {
  modus: 'suche',
  suchtext: '',
  kiEntwurf: '',
  anfrage: null, // { begriffe, text, hinweise } aus anfrageLesen()
  nurGenau: false,
  werte: new Map(), // Spalte -> { ohne, codes } aus werteSetzen() in daten.js
  werteSpalte: -1, // Spalte, deren Werteliste offen ist
  ki: null, // { frage, expr, code, erklaerung, zeilen, n, nBasis, nNA, werte, werteSchluessel, warnungen, sekunden, versuche, auswertung }; expr ist null bei einer Auswertung ohne Filter
  kiNeu: false, // Wertefilter geändert, R rechnet Filter und Auswertung von Claude neu
  kiLaeuft: null, // { frage, basis, start, abbruch }
  kiHinweis: null, // { art: 'fehler' | 'info', titel, text, expr, frage }
  verbindung: null, // null: R hat den letzten Stand bekommen; sonst { titel, text }
  sortierung: [], // [{ spalte, richtung: 'auf' | 'ab' }]
  zeilen: null,
  genau: 0,
  gewaehlt: -1,
  fokusVorher: null,
  verlauf: [],
  verlaufPos: -1,
  ms: 0
}

let daten
let tabelle
let alleZeilen

start()

async function start () {
  try {
    daten = await datenLaden()
  } catch (fehler) {
    $('tabelle').innerHTML = `<div class="laden fehler">${escape(fehler.message)}</div>`
    $('meta').textContent = 'Fehler beim Laden'
    return
  }

  document.body.dataset.modus = 'suche'
  kopfZeigen(daten)

  alleZeilen = new Int32Array(daten.n)
  for (let i = 0; i < daten.n; i++) alleZeilen[i] = i

  tabelle = new Tabelle($('tabelle'), daten, {
    sortieren: sortierungAendern,
    werteOeffnen,
    zeileWaehlen: zeileZeigen,
    markieren: (spalte, text) => zustand.anfrage ? zelleMarkieren(text, zustand.anfrage.begriffe, spalte.index) : null,
    trifft: (spalte, id) => zustand.anfrage ? zelleTrifft(spalte, id, zustand.anfrage.begriffe) : false
  })

  if (!daten.ki.an) {
    const knopf = document.querySelector('[data-modus="ki"]')
    knopf.classList.add('aus')
    knopf.title = daten.ki.grund
    knopf.setAttribute('aria-disabled', 'true')
  }
  eingabe.placeholder = sucheBeispiel()
  eingabeEinrichten()
  hilfeEinrichten()
  zeilenansichtEinrichten()
  aktualisieren()
  // Suchindex und Sortierrang im Leerlauf bauen; wer vorher sucht, bekommt sie sofort gebaut
  suchindexImHintergrund(daten.spalten)
}

// Rechnen: welche Zeilen in welcher Reihenfolge ----

function aktualisieren ({ oben = true } = {}) {
  const t0 = performance.now()
  // Die Zeilen von Claude gelten schon nach dem Wertefilter; rechnet R gerade neu, hält der Wertefilter sie bis dahin knapp
  let zeilen = zustand.ki ? zustand.ki.zeilen : alleZeilen
  let punkte = null
  zustand.genau = 0

  zeilen = werteFiltern(daten.spalten, zeilen, zustand.werte)
  if (zustand.anfrage?.begriffe.length) {
    const ergebnis = suchen(daten.spalten, zeilen, zustand.anfrage)
    zeilen = ergebnis.zeilen
    punkte = ergebnis.punkte
    zustand.genau = ergebnis.genau
  }
  if (zustand.sortierung.length) zeilen = sortieren(daten.spalten, zeilen, zustand.sortierung)
  else if (punkte) zeilen = nachPunkten(zeilen, punkte)

  zustand.zeilen = zeilen
  zustand.ms = performance.now() - t0
  document.body.dataset.ki = zustand.ki ? 'an' : 'aus'

  tabelle.setzen(zeilen, { oben, gefiltert: zeilen.length !== daten.n })
  tabelle.sortierungZeigen(zustand.sortierung)
  tabelle.filterZeigen(zustand.werte)
  wertelisteStand(`${zahl(zeilen.length)} von ${zahl(daten.n)} Zeilen in der Ansicht`)
  leerZeigen()
  statusZeigen()
  filterleisteZeigen()
  ansagen(zeilen.length === daten.n ? `${zahl(zeilen.length)} Zeilen` : `${zahl(zeilen.length)} von ${zahl(daten.n)} Zeilen`)
  standMelden()
}

function sortierungAendern (spalte, mehrere) {
  const vorher = zustand.sortierung.find(s => s.spalte === spalte)
  // Klick: aufsteigend, absteigend, aus
  const naechste = !vorher ? 'auf' : vorher.richtung === 'auf' ? 'ab' : null
  let sortierung = mehrere ? zustand.sortierung.filter(s => s.spalte !== spalte) : []
  if (naechste) sortierung = mehrere && vorher ? zustand.sortierung.map(s => s.spalte === spalte ? { spalte, richtung: naechste } : s) : [...sortierung, { spalte, richtung: naechste }]
  zustand.sortierung = sortierung
  // Große Textspalte zum ersten Mal: erst zeigen, dass gerechnet wird, dann rechnen
  if (sortierenDauert(daten.spalten, sortierung)) {
    document.body.classList.add('sortiert')
    requestAnimationFrame(() => setTimeout(() => {
      aktualisieren({ oben: false })
      document.body.classList.remove('sortiert')
    }, 0))
    return
  }
  aktualisieren({ oben: false })
}

function sortierungText () {
  return zustand.sortierung.map(s => `${daten.spalten[s.spalte].name} ${s.richtung === 'ab' ? '↓' : '↑'}`).join(', ')
}

// Wertefilter: Werte einer Textspalte abhaken (werte.js) ----

function werteOeffnen (i) {
  // Zweiter Klick auf denselben Knopf schließt
  if (wertelisteOffen() && zustand.werteSpalte === i) { wertelisteSchliessen(); return }
  const spalte = daten.spalten[i]
  tabelle.spalteZeigen(i)
  // Anzahl je Wert in der Ansicht ohne den Filter dieser Spalte, sonst stünde bei abgewählten Werten immer 0
  const andere = new Map(zustand.werte)
  andere.delete(i)
  let zeilen = werteFiltern(daten.spalten, zustand.ki ? zustand.ki.zeilen : alleZeilen, andere)
  if (zustand.anfrage?.begriffe.length) zeilen = suchen(daten.spalten, zeilen, zustand.anfrage).zeilen
  zustand.werteSpalte = i
  wertelisteOeffnen({
    spalte,
    anker: tabelle.kopfZellen[i],
    filter: zustand.werte.get(i) ?? null,
    anzahl: verteilung(spalte, zeilen),
    gefiltert: zeilen.length !== daten.n,
    aendern: neu => werteAendern(i, neu),
    schliessen: () => tabelle.kopfZellen[i].querySelector('.sk-filter')?.focus()
  })
  wertelisteStand(`${zahl(zustand.zeilen.length)} von ${zahl(daten.n)} Zeilen in der Ansicht`)
}

// null heißt: alle Werte
function werteAendern (i, filter) {
  if (filter) zustand.werte.set(i, filter)
  else zustand.werte.delete(i)
  aktualisieren()
  kiNeuPlanen()
}

// Kurz für Chips und die Konsole: betreiber_kategorie: Kommune, Lebensmittelhandel · land ohne Bayern
function werteText () {
  return [...zustand.werte].map(([i, f]) => {
    const s = daten.spalten[i]
    const namen = codesOrdnen(s, f.codes).map(c => c < 0 ? 'NA' : s.stufen[c])
    const liste = namen.slice(0, 5).join(', ') + (namen.length > 5 ? ` und ${zahl(namen.length - 5)} weitere` : '')
    if (f.ohne) return `${s.name} ohne ${liste}`
    return namen.length ? `${s.name}: ${liste}` : `${s.name}: keine Werte`
  }).join(' · ')
}

// Was R vom Wertefilter bekommt, als Text; gleich heißt: dieselbe Auswahl
function werteSchluessel () {
  return JSON.stringify(werteFuerR(daten.spalten, zustand.werte))
}

function werteChip (i, f) {
  const s = daten.spalten[i]
  const codes = codesOrdnen(s, f.codes)
  const pillen = codes.slice(0, 3).map(c => `<span class="begriff${c < 0 ? ' na-wert' : ''}">${escape(c < 0 ? 'NA' : s.stufen[c])}</span>`).join('')
  const mehr = codes.length > 3 ? `<span class="leise">+${zahl(codes.length - 3)}</span>` : ''
  const art = f.ohne ? ' ohne' : codes.length ? '' : ': keine Werte'
  return `<div class="chip werte" data-spalte="${i}">
    <button type="button" class="chip-text" data-aktion="werte-oeffnen" data-spalte="${i}" title="Auswahl ändern"><span class="leise">${escape(s.name)}${art}</span>${pillen}${mehr}</button>
    <button type="button" class="chip-x" data-aktion="werte-weg" data-spalte="${i}" title="Wertefilter entfernen" aria-label="Wertefilter für ${escape(s.name)} entfernen">×</button>
  </div>`
}

// Eingabe: Suchen oder KI fragen ----

function eingabeEinrichten () {
  const verzoegerung = daten.n * daten.spalten.length > 400000 ? 140 : 40
  let uhr

  eingabe.addEventListener('input', () => {
    if (zustand.modus !== 'suche') { zustand.kiEntwurf = eingabe.value; return }
    zustand.suchtext = eingabe.value
    clearTimeout(uhr)
    uhr = setTimeout(sucheAnwenden, verzoegerung)
  })

  eingabe.addEventListener('keydown', e => {
    if (zustand.modus === 'ki' && e.key === 'Enter') { e.preventDefault(); kiFragen(eingabe.value); return }
    if (zustand.modus === 'ki' && (e.key === 'ArrowUp' || e.key === 'ArrowDown') && zustand.verlauf.length) {
      e.preventDefault()
      const schritt = e.key === 'ArrowUp' ? 1 : -1
      zustand.verlaufPos = Math.max(-1, Math.min(zustand.verlauf.length - 1, zustand.verlaufPos + schritt))
      eingabe.value = zustand.verlaufPos < 0 ? '' : zustand.verlauf[zustand.verlaufPos]
      zustand.kiEntwurf = eingabe.value
    }
  })

  // Klick irgendwo ins Feld setzt den Cursor ins Eingabefeld
  $('eingabefeld').addEventListener('mousedown', e => {
    if (!e.target.closest('button, input')) { e.preventDefault(); eingabe.focus() }
  })

  const reiter = document.querySelector('.modus')
  reiter.querySelectorAll('button').forEach(knopf => {
    knopf.addEventListener('click', () => modusSetzen(knopf.dataset.modus))
  })
  // Pfeiltasten wechseln den Reiter, der Fokus bleibt auf den Reitern
  reiter.addEventListener('keydown', e => {
    if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return
    e.preventDefault()
    modusSetzen(zustand.modus === 'ki' ? 'suche' : 'ki', { fokus: false })
    reiter.querySelector(`[data-modus="${zustand.modus}"]`).focus()
  })

  document.addEventListener('keydown', e => {
    const imFeld = e.target === eingabe
    if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); eingabe.focus(); eingabe.select(); return }
    if (e.altKey && e.code === 'KeyK') { e.preventDefault(); modusSetzen(zustand.modus === 'ki' ? 'suche' : 'ki'); return }
    if (e.key === '/' && !imFeld && !e.target.closest?.('input, textarea')) { e.preventDefault(); eingabe.focus(); return }
    if (e.key === 'Escape') {
      if (hilfeOffen()) { hilfeZeigen(false); return }
      if (kopfSchliessen()) return
      if (zeilenansichtOffen()) { zeileSchliessen(); return }
      if (zustand.kiLaeuft) { kiAbbrechen(); return }
      if (imFeld && eingabe.value) { eingabe.value = ''; eingabe.dispatchEvent(new Event('input')); return }
      if (imFeld) eingabe.blur()
      return
    }
    if (zeilenansichtOffen() && !imFeld && !e.target.closest?.('input, textarea, button')) {
      if (e.key === 'ArrowDown' || e.key === 'j') { e.preventDefault(); zeileWechseln(1) }
      if (e.key === 'ArrowUp' || e.key === 'k') { e.preventDefault(); zeileWechseln(-1) }
      return
    }
    // In der Tabelle: Pfeile, Bild auf/ab, Pos1/Ende bewegen die Zeile, Enter zeigt sie ganz
    if (e.target === tabelle.scroller && !e.altKey && !e.metaKey && !e.ctrlKey) {
      const schritt = { ArrowDown: 1, ArrowUp: -1, PageDown: tabelle.seite(), PageUp: -tabelle.seite(), Home: -Infinity, End: Infinity }[e.key]
      if (schritt) { e.preventDefault(); tabelle.cursorBewegen(schritt); return }
      if (e.key === 'Enter' && tabelle.cursor >= 0 && tabelle.position(tabelle.cursor) >= 0) { e.preventDefault(); zeileZeigen(tabelle.cursor) }
    }
  })

  setTimeout(() => eingabe.focus(), 50)
}

function sucheAnwenden () {
  zustand.anfrage = zustand.suchtext.trim() ? anfrageLesen(zustand.suchtext, daten.spalten, zustand.nurGenau) : null
  aktualisieren()
}

function modusSetzen (modus, { fokus = true } = {}) {
  if (modus === zustand.modus) { if (fokus) eingabe.focus(); return }
  if (modus === 'ki' && !daten.ki.an) {
    // Bleibt stehen, bis man es wegklickt: den Pfad muss man abschreiben können
    const grund = daten.ki.grund ?? 'Der KI-Filter ist nicht verfügbar.'
    const weiter = /ki = FALSE/.test(grund)
      ? 'Zum Einschalten dav_tabelle() mit ki = TRUE aufrufen.'
      : 'Danach dav_tabelle() neu aufrufen, die Tabelle sucht Claude Code nur beim Start.'
    zustand.kiHinweis = { art: 'info', titel: 'KI fragen ist aus', text: `${grund} ${weiter}` }
    filterleisteZeigen()
    ansagen(`KI fragen ist aus. ${grund}`)
    return
  }
  zustand.modus = modus
  document.body.dataset.modus = modus
  document.querySelectorAll('.modus button').forEach(b => {
    b.setAttribute('aria-selected', String(b.dataset.modus === modus))
    b.tabIndex = b.dataset.modus === modus ? 0 : -1
  })
  eingabe.value = modus === 'suche' ? zustand.suchtext : zustand.kiEntwurf
  eingabe.placeholder = modus === 'suche' ? sucheBeispiel() : `Zeilen auswählen oder zählen lassen, ${kiBeispiel()}`
  $('eingabe-taste').textContent = modus === 'suche' ? '/' : '↵'
  if (fokus) eingabe.focus()
}

// Beispiele aus den echten Spalten, damit klar wird, wie man sucht und fragt ----

const texte = () => daten.spalten.filter(s => (s.typ === 'text' || s.typ === 'faktor') && s.stufen.length && !(daten.zeilennamen && s.index === 0))
// Namen mit Leerzeichen oder Zeichen der Suchsprache in Anführung; mit " geht es gar nicht
const spaltenName = s => /[\s<>=!:]|^-/.test(s.name) ? `"${s.name}"` : s.name
const brauchbar = s => !s.name.includes('"') && s.name.length <= 24

let sucheBeispielText
function sucheBeispiel () {
  if (sucheBeispielText) return sucheBeispielText
  const alleTexte = daten.spalten.filter(s => (s.typ === 'text' || s.typ === 'faktor') && s.stufen.length)
  const freiSpalte = alleTexte.find(s => s.stufen.length > 60) ?? alleTexte[0]
  const kategorieSpalte = texte().find(s => s !== freiSpalte && s.stufen.length >= 2 && s.stufen.length <= 60 && brauchbar(s))
  const zahlen = daten.spalten.filter(s => s.typ === 'zahl' && brauchbar(s) && spanne(s) > 0)
  const zahlSpalte = zahlen.find(s => !s.ohneTrennung) ?? zahlen[0]

  // Alle Beispiele aus derselben Zeile: zusammen abgetippt finden sie dann auch etwas.
  // Keine solche Zeile, etwa weil die Kategorie nur Wörter unter drei Zeichen hat oder die Zahl vorne nur NA:
  // nach und nach mit weniger Teilen
  const F = freiSpalte
  const K = kategorieSpalte
  const Z = zahlSpalte
  const versuche = [[F, K, Z], [F, null, Z], [null, K, Z], [F, K, null], [null, null, Z], [F, null, null], [null, K, null]]
  for (const [frei, kategorie, zahl] of versuche) {
    if (!frei && !kategorie && !zahl) continue
    const r = beispielZeile(frei, kategorie, zahl)
    if (r < 0) continue
    const teile = []
    if (frei) teile.push({ text: erstesWort(frei.text(r)), art: 'wort', spalte: null })
    if (kategorie) teile.push({ text: `${spaltenName(kategorie)}:${erstesWort(kategorie.text(r))}`, art: 'wort', spalte: kategorie.index })
    if (zahl) {
      const v = zahl.werte[r]
      const grenze = runderWert(zahl)
      const g = Number(grenze.replace(',', '.'))
      teile.push({ text: `${spaltenName(zahl)}${v > g ? '>' : v < g ? '<' : '='}${grenze}`, art: 'vergleich', spalte: zahl.index })
    }
    if (!teile.length) continue
    // Das freie Wort zuletzt, wenn es vorne mit dem nächsten Teil zu einem Spaltennamen mit Leerzeichen verschmilzt
    const folgen = frei && teile.length > 1 ? [teile, [...teile.slice(1), teile[0]]] : [teile]
    const folge = folgen.find(f => soVerstanden(f))
    if (folge) {
      sucheBeispielText = `Suchen … z. B. ${folge.map(t => t.text).join('   ')}`
      return sucheBeispielText
    }
  }
  sucheBeispielText = 'Suchen …'
  return sucheBeispielText
}

// Liest die Suche das Beispiel Teil für Teil so, wie es gebaut wurde?
function soVerstanden (teile) {
  const { begriffe, hinweise } = anfrageLesen(teile.map(t => t.text).join('   '), daten.spalten)
  return !hinweise.length && begriffe.length === teile.length &&
    begriffe.every((b, i) => b.art === teile[i].art && b.spalte === teile[i].spalte && !b.ausschluss)
}

// Eine Zeile, in der alle Beispielspalten etwas Brauchbares haben, am liebsten mit dem häufigsten freien Text
function beispielZeile (frei, kategorie, zahlSpalte) {
  const passt = r => (!frei || erstesWort(frei.text(r))) &&
    (!kategorie || erstesWort(kategorie.text(r))) &&
    (!zahlSpalte || Number.isFinite(zahlSpalte.werte[r]))
  const bis = Math.min(daten.n, 50000)
  const lieblings = frei ? verteilungAlle(frei).oben[0] : undefined
  if (lieblings !== undefined) {
    for (let r = 0; r < bis; r++) if (frei.codes[r] === lieblings && passt(r)) return r
  }
  for (let r = 0; r < bis; r++) if (passt(r)) return r
  return -1
}

function erstesWort (text) {
  return (text ?? '').match(/[\p{L}\p{N}]{3,}/u)?.[0].toLowerCase() ?? null
}

// Ungefähr der Median, aus den Balken der Kopfgrafik, auf eine geltende Stelle gerundet
function runderWert (s) {
  const v = verteilungAlle(s)
  let summe = 0
  let b = 0
  while (b < v.balken.length - 1 && (summe += v.balken[b]) < v.endlich / 2) b++
  const mitte = v.min + (b + 0.5) * (v.max - v.min) / v.balken.length
  if (mitte === 0) return '0'
  const stelle = 10 ** Math.floor(Math.log10(Math.abs(mitte)))
  const rund = Number((Math.round(mitte / stelle) * stelle).toPrecision(12))
  return String(rund).replace('.', ',')
}

let kiBeispielText
function kiBeispiel () {
  if (kiBeispielText) return kiBeispielText
  const kategorie = texte().find(s => s.stufen.length >= 2 && s.stufen.length <= 60)
  // Die Zahlenspalte mit der größten Spanne, ohne Jahre und Codes; spanne() liest den gemerkten Bereich
  const zahlen = daten.spalten
    .filter(s => s.typ === 'zahl' && !s.ohneTrennung)
    .map(s => [s, spanne(s)])
    .filter(([, w]) => w >= 0)
    .sort((a, b) => b[1] - a[1])[0]?.[0]
  if (kategorie && zahlen) kiBeispielText = `z. B. „wie viele je ${kategorie.name}?“ oder „nur ${kategorie.stufen[0]}, mit ${zahlen.name} über dem Durchschnitt“`
  else if (kategorie) kiBeispielText = `z. B. „wie viele je ${kategorie.name}?“ oder „alle außer ${kategorie.stufen[0]}“`
  else if (zahlen) kiBeispielText = `z. B. „die zehn höchsten Werte bei ${zahlen.name}“`
  else kiBeispielText = 'z. B. „Zeilen ohne fehlende Werte“'
  return kiBeispielText
}

// KI fragen ----

async function kiFragen (text) {
  const frage = text.trim()
  if (!frage || zustand.kiLaeuft) return
  zustand.verlauf = [frage, ...zustand.verlauf.filter(f => f !== frage)].slice(0, 30)
  zustand.verlaufPos = -1

  // Eine Anschlussfrage baut auf dem Filter auf, der jetzt gilt; der Wertefilter gilt in R vor dem von Claude
  const basis = zustand.ki
  const gesendet = werteSchluessel()
  const abbruch = new AbortController()
  zustand.kiLaeuft = { frage, basis, start: performance.now(), abbruch }
  zustand.kiHinweis = null
  document.body.classList.add('ki-laeuft')
  filterleisteZeigen()
  const uhr = setInterval(uhrZeigen, 100)
  let neu = false

  try {
    // Antwort von dav_tabelle_ki_filtern() in R/dav_tabelle_ki.R
    const antwort = await fetch(adresse('ki'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ frage, filter: basis?.expr ?? null, auswertung: basis?.auswertung?.spec ?? null, werte: JSON.parse(gesendet) }),
      signal: abbruch.signal
    })
    const e = await jsonLesen(antwort)
    if (e.abgebrochen) return
    if (zustand.ki !== basis) {
      zustand.kiHinweis = { art: 'info', titel: 'Antwort verworfen', text: 'Der KI-Filter wurde inzwischen geändert, die Antwort baut noch auf dem alten auf.', frage }
    } else if (!e.ok) {
      zustand.kiHinweis = { art: 'fehler', titel: 'Das ging nicht', text: e.fehler, expr: e.expr, frage }
    } else if (!e.filter && !e.auswertung) {
      zustand.kiHinweis = { art: 'info', titel: 'Geht so nicht', text: e.erklaerung, frage }
    } else {
      // Prüft Zeilen und Ergebnis gegen die Tabelle und wirft, wenn sie nicht passen. Eine Auswertung ohne Filter zählt alle Zeilen
      const { zeilen, nNA } = e.filter ? kiZeilen(e, daten.n) : { zeilen: alleZeilen, nNA: 0 }
      const auswertung = e.auswertung ? auswertungLesen(e.auswertung) : null
      zustand.ki = {
        frage,
        expr: e.filter ? e.expr : null,
        auswertung,
        code: e.code,
        erklaerung: e.erklaerung,
        zeilen,
        n: zeilen.length,
        nBasis: e.n_basis ?? daten.n,
        nNA,
        werte: e.werte ?? '',
        werteSchluessel: gesendet,
        warnungen: e.warnungen ?? [],
        sekunden: e.sekunden,
        versuche: e.versuche
      }
      neu = true
      // Während Claude rechnete, wurden Werte an- oder abgehakt
      if (werteSchluessel() !== gesendet) kiNeuPlanen(0)
      zustand.kiEntwurf = ''
      if (zustand.modus === 'ki') eingabe.value = ''
    }
  } catch (fehler) {
    if (fehler.name === 'AbortError') {
      // abgebrochen: nichts zu melden
    } else if (fehler.name === 'TypeError') {
      verbindungVerloren()
      zustand.kiHinweis = { art: 'fehler', titel: 'Das ging nicht', text: 'Keine Antwort von R. Läuft die Sitzung noch?', frage }
    } else {
      zustand.kiHinweis = { art: 'fehler', titel: 'Das ging nicht', text: fehler.message, frage }
    }
  } finally {
    clearInterval(uhr)
    zustand.kiLaeuft = null
    document.body.classList.remove('ki-laeuft')
    // Nur ein neuer Filter ändert die Zeilen; sonst bleibt die Tabelle, wo sie war
    if (neu) aktualisieren()
    else filterleisteZeigen()
    if (zustand.kiHinweis) ansagen(`${zustand.kiHinweis.titel}: ${zustand.kiHinweis.text ?? ''}`)
  }
}

// Neuer Wertefilter: R rechnet Filter und Auswertung von Claude noch einmal, ohne Claude zu fragen
// (dav_tabelle_ki_neu() in R/dav_tabelle_ki.R). Wer schnell mehrere Haken setzt, löst nur eine Rechnung aus
let kiNeuUhr
let kiNeuAbbruch = null

function kiNeuPlanen (warten = 350) {
  clearTimeout(kiNeuUhr)
  if (!zustand.ki || zustand.ki.werteSchluessel === werteSchluessel()) {
    if (zustand.kiNeu) { zustand.kiNeu = false; filterleisteZeigen() }
    return
  }
  if (!zustand.kiNeu) { zustand.kiNeu = true; filterleisteZeigen() }
  kiNeuUhr = setTimeout(kiNeuRechnen, warten)
}

async function kiNeuRechnen () {
  const ki = zustand.ki
  if (!ki) return
  const schluessel = werteSchluessel()
  kiNeuAbbruch?.abort()
  const abbruch = new AbortController()
  kiNeuAbbruch = abbruch
  document.body.classList.add('rechnet')
  try {
    const antwort = await fetch(adresse('ki_neu'), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ filter: ki.expr, auswertung: ki.auswertung?.spec ?? null, werte: JSON.parse(schluessel) }),
      signal: abbruch.signal
    })
    const e = await jsonLesen(antwort)
    // Inzwischen eine neue Frage oder eine neuere Rechnung: diese Antwort gilt nicht mehr
    if (zustand.ki !== ki || kiNeuAbbruch !== abbruch) return
    if (!e.ok) throw new Error(e.fehler)
    const { zeilen, nNA } = e.filter ? kiZeilen(e, daten.n) : { zeilen: alleZeilen, nNA: 0 }
    // Dasselbe Objekt, damit eine laufende Anschlussfrage nicht als veraltet gilt
    Object.assign(ki, {
      zeilen,
      n: zeilen.length,
      nBasis: e.n_basis,
      nNA,
      werte: e.werte ?? '',
      werteSchluessel: schluessel,
      code: e.code,
      warnungen: e.warnungen ?? [],
      auswertung: e.auswertung ? auswertungLesen(e.auswertung) : null
    })
    zustand.kiNeu = false
    aktualisieren({ oben: false })
    kiNeuPlanen(0)
  } catch (fehler) {
    if (fehler.name === 'AbortError' || zustand.ki !== ki) return
    if (fehler.name === 'TypeError') verbindungVerloren()
    const grund = fehler.name === 'TypeError' ? 'Keine Antwort von R.' : fehler.message
    zustand.kiHinweis = { art: 'fehler', titel: 'Neu rechnen ging nicht', text: `${grund} Darum ist der KI-Filter weg; die Frage lässt sich neu stellen.`, frage: ki.frage }
    zustand.ki = null
    zustand.kiNeu = false
    aktualisieren()
  } finally {
    if (kiNeuAbbruch === abbruch) {
      kiNeuAbbruch = null
      document.body.classList.remove('rechnet')
    }
  }
}

// R beendet den Claude-Prozess (dav_tabelle_ki_abbrechen()), der Browser wartet nicht mehr
function kiAbbrechen () {
  const lauf = zustand.kiLaeuft
  if (!lauf) return
  fetch('ki_abbrechen', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' }).catch(() => {})
  lauf.abbruch.abort()
  meldung('Frage abgebrochen')
}

async function jsonLesen (antwort) {
  if (!(antwort.headers.get('content-type') ?? '').includes('json')) throw new Error(`R hat mit ${antwort.status} geantwortet statt mit einem Ergebnis.`)
  return antwort.json()
}

function uhrZeigen () {
  const ziel = document.querySelector('.ki-uhr')
  if (ziel && zustand.kiLaeuft) ziel.textContent = sekunden((performance.now() - zustand.kiLaeuft.start) / 1000)
}

// Ausgeben: Filterleiste, Status, leere Ansicht ----

function filterleisteZeigen () {
  const karten = []
  const teile = []

  if (zustand.verbindung) {
    const v = zustand.verbindung
    karten.push(`<div class="karte fehler verbindung"${v.ganz ? ' data-ganz' : ''}>
      <div class="karte-text">
        <div class="karte-kopf"><span class="karte-titel">${escape(v.titel)}</span></div>
        <div class="verbindung-text">${escape(v.text)}</div>
      </div>
      <div class="hinweis-knoepfe">${mehrKnopf(v)}</div>
    </div>`)
  }

  if (zustand.kiLaeuft) {
    karten.push(`<div class="karte ki laeuft">
      <div class="karte-kopf"><span class="funke-punkt"></span><span class="karte-frage">Claude übersetzt „${escape(zustand.kiLaeuft.frage)}“</span> <span class="ki-uhr leise" aria-hidden="true">0,0 s</span></div>
      <button type="button" class="knopf leise" data-aktion="ki-abbrechen" title="Beendet Claude in R (Esc)">Abbrechen</button>
    </div>`)
  } else if (zustand.kiHinweis) {
    const h = zustand.kiHinweis
    karten.push(`<div class="karte hinweis ${h.art === 'fehler' ? 'fehler' : 'info'}"${h.ganz ? ' data-ganz' : ''}>
      <div class="karte-text">
        <div class="karte-kopf"><span class="karte-titel">${escape(h.titel)}</span>${h.frage ? `<span class="leise frage"><span class="trenner"> · </span>„${escape(h.frage)}“</span>` : ''}</div>
        <div class="hinweis-text" title="${escape(h.text ?? '')}">${escape(h.text ?? '')}</div>
        ${h.expr ? `<code class="ausdruck" title="${escape(h.expr)}"><span>${escape(h.expr)}</span></code>` : ''}
      </div>
      <div class="hinweis-knoepfe">
        ${mehrKnopf(h)}
        <button type="button" class="knopf leise" data-aktion="hinweis-weg" title="Schließen" aria-label="Hinweis schließen">×</button>
      </div>
    </div>`)
  }

  if (zustand.ki) {
    const k = zustand.ki
    const a = k.auswertung
    const na = k.nNA > 0 ? ` · ${zahl(k.nNA)} mit NA verworfen` : ''
    const warnung = k.warnungen.length ? `<div class="warnung">Warnung aus R: ${escape(k.warnungen.join(' · '))}</div>` : ''
    const ausdruck = k.expr ? `<code class="ausdruck" title="So wurde in R gefiltert: ${escape(k.expr)}">${escape(k.expr)}</code>` : ''
    // Mit Wertefilter rechnet Claude nur über die ausgewählten Zeilen
    const auswahl = k.werte ? ' der Auswahl' : ''
    let fuss = `${zahl(k.n)} von ${zahl(k.nBasis)} Zeilen${auswahl}${na}`
    if (a) {
      const gruppen = a.spalten.some(s => s.gruppe)
        ? `${a.zeilen < a.nGruppen ? `${zahl(a.zeilen)} von ` : ''}${zahl(a.nGruppen)} ${a.nGruppen === 1 ? 'Gruppe' : 'Gruppen'} · `
        : ''
      const alle = k.werte ? `die ${zahl(k.nBasis)} Zeilen der Auswahl` : `alle ${zahl(daten.n)} Zeilen`
      fuss = `${gruppen}gezählt über ${k.expr ? fuss : alle}`
    }
    if (zustand.kiNeu) fuss = '<span class="neu-rechnen">Rechnet mit der neuen Auswahl …</span>'
    const weg = a ? 'KI-Auswertung entfernen' : 'KI-Filter entfernen'
    karten.push(`<div class="karte ki${a ? ' mit-auswertung' : ''}${zustand.kiNeu ? ' veraltet' : ''}">
      <div class="karte-text">
        <div class="karte-kopf"><svg class="funke" viewBox="0 0 16 16" aria-hidden="true"><path d="M8 1.5l1.6 4.2 4.4 1.3-4.4 1.3L8 12.5 6.4 8.3 2 7l4.4-1.3z"/></svg><span class="erklaerung" title="${escape(k.erklaerung)}">${escape(k.erklaerung)}</span></div>
        ${ausdruck}
        ${a ? auswertungHtml(a) : ''}
        <div class="karte-fuss">
          <span class="fuss-text leise">${fuss} · <span class="dauer">${sekunden(k.sekunden)}${k.versuche > 1 ? ', im zweiten Versuch' : ''}</span><span class="frage"> · „${escape(k.frage)}“</span></span>
          <span class="karte-aktionen">
            ${a ? '<button type="button" class="knopf" data-aktion="ergebnis-kopieren" title="Ergebnis als Tabelle in die Zwischenablage, etwa für Excel">Ergebnis kopieren</button>' : ''}
            <button type="button" class="knopf" data-aktion="code-kopieren" title="dplyr-Code in die Zwischenablage">R-Code kopieren</button>
          </span>
        </div>
        ${warnung}
      </div>
      <div class="karte-knoepfe">
        <button type="button" class="knopf leise" data-aktion="ki-weg" title="${weg}" aria-label="${weg}">×</button>
      </div>
    </div>`)
  }

  // Was die Tabelle gerade zeigt: Suche, Wertefilter, Sortierung. Eine Zeile direkt über der Tabelle
  const anfrage = zustand.anfrage
  if (anfrage?.begriffe.length) {
    const n = zustand.zeilen.length
    const unscharf = n - zustand.genau
    const schalter = unscharf > 0 || zustand.nurGenau
      ? `<button type="button" class="chip-knopf" data-aktion="nur-genau">${zustand.nurGenau ? 'auch unscharfe zeigen' : 'nur genaue zeigen'}</button>`
      : ''
    // So, wie die Suche die Eingabe verstanden hat
    const begriffe = anfrage.begriffe.map(b => `<span class="begriff${b.art === 'fehler' ? ' falsch' : ''}">${escape(begriffText(b))}</span>`).join('')
    teile.push(`<div class="chip suche" title="Suche: ${escape(zustand.suchtext.trim())}"><span class="leise">Suche</span><span class="begriffe">${begriffe}</span><span class="treffer">${zahl(n)} Treffer${unscharf > 0 ? ` <span class="leise">(${zahl(zustand.genau)} genau, ${zahl(unscharf)} unscharf)</span>` : ''}</span>${schalter}
      <button type="button" class="chip-x" data-aktion="suche-weg" title="Suche leeren" aria-label="Suche leeren">×</button></div>`)
  }

  for (const [i, f] of zustand.werte) teile.push(werteChip(i, f))

  if (zustand.sortierung.length) {
    teile.push(`<div class="chip"><span class="leise">Sortiert nach</span> ${escape(sortierungText())}<button type="button" class="chip-x" data-aktion="sortierung-weg" title="Sortierung aufheben" aria-label="Sortierung aufheben">×</button></div>`)
  }

  if (anfrage?.hinweise.length) {
    teile.push(`<div class="suchhinweise">${anfrage.hinweise.map(h => `<div>${escape(h)}</div>`).join('')}</div>`)
  }

  // Was schon zu sehen war, taucht beim Neuzeichnen nicht noch einmal auf
  const leiste = $('filterleiste')
  const teil = k => k.className + (k.dataset.spalte ?? '')
  const vorher = new Set([...leiste.querySelectorAll('.karte, .chip, .suchhinweise')].map(teil))
  const kartenHtml = karten.join('')
  leiste.innerHTML = kartenHtml + (teile.length ? `<div class="chips">${teile.join('')}</div>` : '')
  for (const k of leiste.querySelectorAll('.karte, .chip, .suchhinweise')) if (vorher.has(teil(k))) k.style.animation = 'none'
  leiste.hidden = karten.length + teile.length === 0
  // Neue Karten von oben zeigen, auch wenn die Leiste vorher gescrollt war
  if (kartenHtml !== leisteKarten) leiste.scrollTop = 0
  leisteKarten = kartenHtml
  leisteEinpassen()
}

let leisteKarten = ''

// Ohne Gruppen und mit einer Zeile groß als Zahlen, sonst als kleine Tabelle, die in sich scrollt
function auswertungHtml (a) {
  const zahlKlasse = s => s.typ === 'zahl' ? ' class="zahl"' : ''
  if (a.zeilen === 1 && !a.spalten.some(s => s.gruppe)) {
    return `<div class="auswertung einzeln">${a.spalten.map(s => `<div class="einzelwert"><span class="wert-zahl${s.werte[0] === null ? ' na' : ''}">${escape(auswertungWert(s.werte[0], s.typ))}</span><span class="wert-name">${escape(s.name)}</span></div>`).join('')}</div>`
  }
  const kopf = a.spalten.map(s => `<th scope="col"${zahlKlasse(s)}>${escape(s.name)}</th>`).join('')
  const zeilen = []
  for (let i = 0; i < a.zeilen; i++) {
    zeilen.push(`<tr>${a.spalten.map(s => {
      const w = s.werte[i]
      const klassen = [s.typ === 'zahl' ? 'zahl' : '', s.gruppe ? 'gruppe' : '', w === null ? 'na' : ''].filter(Boolean).join(' ')
      return `<td${klassen ? ` class="${klassen}"` : ''}>${escape(auswertungWert(w, s.typ, s.gruppe))}</td>`
    }).join('')}</tr>`)
  }
  return `<div class="auswertung" tabindex="0" role="region" aria-label="Ergebnis der Auswertung"><table><thead><tr>${kopf}</tr></thead><tbody>${zeilen.join('')}</tbody></table></div>`
}

function mehrKnopf (karte) {
  return `<button type="button" class="knopf leise mehr" data-aktion="mehr" aria-expanded="${!!karte.ganz}"${karte.ganz ? '' : ' hidden'}>${karte.ganz ? 'weniger' : 'mehr'}</button>`
}

// Höhe aufgeklappter Karten in Zeilen, bevor ihr Text in sich scrollt (--ganz-hoehe in app.css). Erst ganz, dann
// nicht weniger, als eine gekürzte Karte zeigt; niedriger nur, wenn auch die Tabelle schon Platz abgibt
const GANZ_ZEILEN = [Infinity, 14, 10, 7]
const GANZ_NOTFALL = [...GANZ_ZEILEN, 5, 3.5, 2.5]

// Alles in der Leiste soll ohne Scrollen zu sehen sein. Reicht der Platz nicht: Hinweise kürzen (knapp), dann eine
// Zeile je Hinweis (knapper); aufgeklappte Texte werden erst niedriger, wenn auch das nicht reicht. Passt es dann
// noch immer nicht, gibt die Tabelle Platz ab (body.eng, body.enger), und als Letztes zählen nur die Knöpfe.
function leisteEinpassen () {
  const leiste = $('filterleiste')
  document.body.classList.remove('eng', 'enger')
  if (leiste.hidden || !leiste.querySelector('.karte')) {
    stufeSetzen(leiste, '', null)
    return weiterMarkieren(leiste)
  }
  const ganz = leiste.querySelector('.karte[data-ganz]') !== null
  if (!einpassen(leiste, ganz ? GANZ_ZEILEN : [null], false)) {
    document.body.classList.add('eng')
    const hoehen = ganz ? GANZ_NOTFALL : [null]
    // Winzige Fenster: auch die Statuszeile weicht, die Zahl der Zeilen steht dann noch in den Karten
    if (!einpassen(leiste, hoehen, false)) {
      document.body.classList.add('enger')
      if (!einpassen(leiste, hoehen, true)) stufeSetzen(leiste, 'knapper', hoehen[hoehen.length - 1])
    }
  }
  weiterMarkieren(leiste)
}

function stufeSetzen (leiste, stufe, zeilen) {
  leiste.classList.toggle('knapp', stufe !== '')
  leiste.classList.toggle('knapper', stufe === 'knapper')
  if (zeilen === null) leiste.style.removeProperty('--ganz-hoehe')
  else leiste.style.setProperty('--ganz-hoehe', zeilen === Infinity ? 'none' : `calc(${zeilen} * 1lh)`)
  mehrZeigen(leiste)
}

// Was zu sehen sein muss, auch wenn nicht alles passt: Knöpfe, Chips, Suchhinweise, die KI-Karte mit dem Filter und
// aufgeklappte Karten. Je Höhe zuerst die Stufe, bei der alles passt, sonst die knappste, bei der das Wichtige zu
// sehen ist; höhere aufgeklappte Texte gehen vor. Notfalls reichen die Knöpfe der Karten
function einpassen (leiste, hoehen, notfalls) {
  let karten = null
  for (const zeilen of hoehen) {
    let wichtig = null
    for (const stufe of ['', 'knapp', 'knapper']) {
      stufeSetzen(leiste, stufe, zeilen)
      if (leiste.scrollHeight <= leiste.clientHeight + 1) return true
      if (!ganzZuSehen(leiste, '.karte [data-aktion]')) continue
      if (karten === null || karten[1] === zeilen) karten = [stufe, zeilen]
      if (ganzZuSehen(leiste, '[data-aktion], .suchhinweise, .karte.ki, .karte[data-ganz]')) wichtig = stufe
    }
    if (wichtig !== null) {
      stufeSetzen(leiste, wichtig, zeilen)
      return true
    }
  }
  if (!notfalls || karten === null) return false
  stufeSetzen(leiste, ...karten)
  return true
}

// Gemessen ab dem Anfang der Leiste, als wäre sie ganz nach oben gescrollt; clientHeight ist gerundet, darum das Rechteck
function ganzZuSehen (leiste, auswahl) {
  const grenze = leiste.getBoundingClientRect().bottom - leiste.scrollTop
  return [...leiste.querySelectorAll(auswahl)].every(k => k.hidden || k.getBoundingClientRect().bottom <= grenze)
}

// Aufgeklappte Texte, die in sich scrollen: mit der Tastatur erreichbar und unten ausgeblendet, solange noch etwas kommt
function weiterMarkieren (leiste) {
  for (const box of leiste.querySelectorAll('.karte[data-ganz] .karte-text')) {
    const scrollt = box.scrollHeight > box.clientHeight + 1
    if (scrollt) box.setAttribute('tabindex', '0')
    else box.removeAttribute('tabindex')
    weiterSetzen(box)
  }
}

function weiterSetzen (box) {
  box.toggleAttribute('data-weiter', box.scrollTop + box.clientHeight < box.scrollHeight - 1)
}

// „mehr“ nur, wo Text abgeschnitten oder ausgeblendet ist. Erst ohne die Knöpfe messen: Sie nehmen selbst Platz weg.
// Die Frage zählt nur, wenn sie gekürzt dasteht; ganz ausgeblendet ist sie in niedrigen Fenstern, und sie steht
// ohnehin im Eingabefeld
function mehrZeigen (leiste) {
  const knoepfe = [...leiste.querySelectorAll('[data-aktion="mehr"]')]
  for (const k of knoepfe) k.hidden = true
  const gekuerzt = t => t.scrollHeight > t.clientHeight + 1 || t.scrollWidth > t.clientWidth + 1
  const weg = t => !t.getClientRects().length || gekuerzt(t)
  const zeigen = knoepfe.map(k => {
    const karte = k.closest('.karte')
    if (karte.hasAttribute('data-ganz')) return true
    return [...karte.querySelectorAll('.hinweis-text, .verbindung-text, .ausdruck, .ausdruck > span')].some(weg) ||
      [...karte.querySelectorAll('.frage')].some(f => f.getClientRects().length > 0 && gekuerzt(f))
  })
  knoepfe.forEach((k, i) => { k.hidden = !zeigen[i] })
}

// scroll steigt nicht auf, darum beim Abwärtsweg mithören
$('filterleiste').addEventListener('scroll', e => {
  if (e.target.matches?.('.karte[data-ganz] .karte-text')) weiterSetzen(e.target)
}, true)

let einpassenGeplant = false
window.addEventListener('resize', () => {
  if (einpassenGeplant || !daten) return
  einpassenGeplant = true
  requestAnimationFrame(() => { einpassenGeplant = false; leisteEinpassen() })
})

function begriffText (b) {
  const ohne = b.ausschluss ? 'ohne ' : ''
  if (b.beschreibung) return ohne + b.beschreibung
  if (b.art === 'fehler') return b.wert
  return `${ohne}„${b.wert}“`
}

$('filterleiste').addEventListener('click', e => {
  const aktion = e.target.closest('[data-aktion]')?.dataset.aktion
  if (!aktion) return
  if (aktion === 'ki-abbrechen') kiAbbrechen()
  if (aktion === 'hinweis-weg') { zustand.kiHinweis = null; filterleisteZeigen() }
  if (aktion === 'mehr') {
    const verbindung = !!e.target.closest('.verbindung')
    const karte = verbindung ? zustand.verbindung : zustand.kiHinweis
    if (!karte) return
    karte.ganz = !karte.ganz
    filterleisteZeigen()
    // Nach dem Neuzeichnen bleibt der Fokus auf dem Knopf
    $('filterleiste').querySelector(`.karte${verbindung ? '.verbindung' : '.hinweis'} [data-aktion="mehr"]`)?.focus()
  }
  if (aktion === 'ki-weg') kiFilterWeg()
  if (aktion === 'code-kopieren') kopieren(zustand.ki.code, 'R-Code kopiert')
  if (aktion === 'ergebnis-kopieren' && zustand.ki?.auswertung) kopieren(auswertungTsv(zustand.ki.auswertung), 'Ergebnis kopiert')
  if (aktion === 'sortierung-weg') { zustand.sortierung = []; aktualisieren() }
  if (aktion === 'werte-oeffnen') werteOeffnen(Number(e.target.closest('[data-spalte]').dataset.spalte))
  if (aktion === 'werte-weg') {
    const i = Number(e.target.closest('[data-spalte]').dataset.spalte)
    if (zustand.werteSpalte === i) wertelisteSchliessen({ fokus: false })
    werteAendern(i, null)
  }
  if (aktion === 'suche-weg') {
    zustand.suchtext = ''
    if (zustand.modus === 'suche') eingabe.value = ''
    sucheAnwenden()
  }
  if (aktion === 'nur-genau') { zustand.nurGenau = !zustand.nurGenau; sucheAnwenden() }
})

// Baut eine laufende Anschlussfrage auf diesem Filter auf, ist sie hinfällig
function kiFilterWeg () {
  if (zustand.kiLaeuft && zustand.kiLaeuft.basis === zustand.ki) kiAbbrechen()
  clearTimeout(kiNeuUhr)
  kiNeuAbbruch?.abort()
  zustand.kiNeu = false
  zustand.ki = null
  aktualisieren()
}

function statusZeigen () {
  const n = zustand.zeilen.length
  $('status-zeilen').innerHTML = n === daten.n
    ? `<strong>${zahl(n)}</strong> Zeilen`
    : `<strong>${zahl(n)}</strong> von ${zahl(daten.n)} Zeilen`
  const dauer = zustand.anfrage || zustand.werte.size || zustand.sortierung.length ? `${zustand.ms < 1 ? '<1' : Math.round(zustand.ms)} ms · ` : ''
  $('status-rechts').innerHTML = `${dauer}<kbd>/</kbd> suchen · <kbd>⌥K</kbd> KI · Klick auf eine Zeile zeigt sie ganz`
}

function leerZeigen () {
  if (zustand.zeilen.length) return
  const tipps = []
  if (zustand.anfrage) tipps.push('<button type="button" class="knopf" data-leer="suche">Suche leeren</button>')
  if (zustand.werte.size) tipps.push(`<button type="button" class="knopf" data-leer="werte">${zustand.werte.size === 1 ? 'Wertefilter entfernen' : 'Alle Wertefilter entfernen'}</button>`)
  if (zustand.ki) tipps.push('<button type="button" class="knopf" data-leer="ki">KI-Filter entfernen</button>')
  const hinweise = zustand.anfrage?.hinweise ?? []
  const text = daten.n === 0 ? 'Die Tabelle hat keine Zeilen.' : 'Keine Zeile passt.'
  tabelle.leerZeigen(`<div class="leer-text">${text}</div>` +
    (hinweise.length ? `<div class="leer-hinweise">${hinweise.map(h => `<div>${escape(h)}</div>`).join('')}</div>` : '') +
    `<div class="leer-knoepfe">${tipps.join('')}</div>`)
}

document.addEventListener('click', e => {
  const leer = e.target.closest('[data-leer]')?.dataset.leer
  if (leer === 'suche') { zustand.suchtext = ''; if (zustand.modus === 'suche') eingabe.value = ''; sucheAnwenden() }
  if (leer === 'ki') kiFilterWeg()
  if (leer === 'werte') {
    wertelisteSchliessen({ fokus: false })
    zustand.werte.clear()
    aktualisieren()
    kiNeuPlanen()
  }
})

// Für Screenreader: nur das Ergebnis, nicht jeden Zwischenstand
let ansageUhr
let angesagt = ''
function ansagen (text) {
  clearTimeout(ansageUhr)
  ansageUhr = setTimeout(() => {
    if (text === angesagt) return
    angesagt = text
    $('ansage').textContent = text
  }, 500)
}

// Hilfe zur Suche ----

function hilfeEinrichten () {
  $('hilfe-knopf').addEventListener('click', e => { e.preventDefault(); hilfeZeigen(!hilfeOffen()) })
  document.addEventListener('mousedown', e => {
    if (hilfeOffen() && !e.target.closest('#hilfe, #hilfe-knopf')) hilfeZeigen(false)
  })
}

function hilfeOffen () {
  return !$('hilfe').hidden
}

function hilfeZeigen (offen) {
  $('hilfe').hidden = !offen
  $('hilfe-knopf').setAttribute('aria-expanded', String(offen))
  if (!offen && $('hilfe').contains(document.activeElement)) $('hilfe-knopf').focus()
}

// Zeilenansicht: eine Zeile mit allen Spalten ----

function zeilenansichtEinrichten () {
  $('zeile-zu').addEventListener('click', zeileSchliessen)
  $('zeile-vor').addEventListener('click', () => zeileWechseln(-1))
  $('zeile-nach').addEventListener('click', () => zeileWechseln(1))
  $('zeile-inhalt').addEventListener('click', e => {
    const wert = e.target.closest('dd')
    if (wert && !window.getSelection()?.toString()) kopieren(wert.dataset.wert ?? wert.textContent, 'Wert kopiert')
  })
}

function zeileZeigen (id) {
  const ansicht = $('zeile')
  const warOffen = zeilenansichtOffen()
  zustand.gewaehlt = id
  tabelle.waehlen(id)
  const pos = tabelle.position(id)
  $('zeile-titel').innerHTML = `${zahl(id + 1)} <span class="leise klein">${pos >= 0 ? `· ${zahl(pos + 1)}. von ${zahl(zustand.zeilen.length)} in der Ansicht` : ''}</span>`
  const begriffe = zustand.anfrage?.begriffe ?? []
  // Voller Wert, auch wo die Tabelle Stellen wegrundet
  $('zeile-inhalt').innerHTML = daten.spalten.map(s => {
    const t = s.textGenau(id)
    let wert
    if (t === null) wert = '<span class="na">NA</span>'
    else if (t === 'NaN' && s.istNA(id)) wert = '<span class="na">NaN</span>'
    else if (s.typ === 'text' || s.typ === 'faktor') wert = (begriffe.length && zelleMarkieren(t, begriffe, s.index)) || escape(t)
    else wert = escape(t)
    return `<div class="feld"><dt>${escape(s.name)} <span class="typ">${escape(typText(s))}</span></dt><dd title="Klick kopiert den Wert" data-wert="${escape(t ?? 'NA')}">${wert}</dd></div>`
  }).join('')
  ansicht.classList.add('offen')
  ansicht.inert = false
  ansicht.removeAttribute('aria-hidden')
  if (!warOffen) {
    zustand.fokusVorher = document.activeElement
    ansicht.focus({ preventScroll: true })
  }
}

function zeileWechseln (schritt) {
  if (zustand.gewaehlt < 0 || !zustand.zeilen.length) return
  const pos = tabelle.position(zustand.gewaehlt)
  const neu = pos < 0 ? 0 : Math.max(0, Math.min(zustand.zeilen.length - 1, pos + schritt))
  const id = zustand.zeilen[neu]
  zeileZeigen(id)
  tabelle.zeigen(id)
}

function zeileSchliessen () {
  const ansicht = $('zeile')
  const fokusDrin = ansicht.contains(document.activeElement)
  zustand.gewaehlt = -1
  tabelle.waehlen(-1)
  ansicht.classList.remove('offen')
  ansicht.inert = true
  ansicht.setAttribute('aria-hidden', 'true')
  if (fokusDrin) {
    const ziel = zustand.fokusVorher?.isConnected && zustand.fokusVorher !== document.body ? zustand.fokusVorher : tabelle.scroller
    ziel.focus({ preventScroll: true })
  }
}

function zeilenansichtOffen () {
  return $('zeile').classList.contains('offen')
}

// An R melden, was gerade zu sehen ist; dav_tabelle_zeilen() holt es ab ----
// Format: 4 Bytes Länge, JSON-Kopf, Nullbytes bis zum Vielfachen von 4, dann int32 je Zeile (0-basiert).
// R liest es mit dav_tabelle_stand_lesen() in R/dav_tabelle.R.

let standUhr
let standUnterwegs = false
let standNochmal = false

// Zurück im Verlauf zeigt der Browser die alte Seite aus dem Speicher; R hat inzwischen vielleicht ein anderes Blatt
addEventListener('pageshow', e => { if (e.persisted && daten?.blatt) standMelden(true) })

function standMelden (sofort = false) {
  clearTimeout(standUhr)
  standUhr = setTimeout(standSenden, sofort ? 0 : 400)
}

// Immer nur eine Meldung unterwegs, damit R die Stände in der richtigen Reihenfolge bekommt
async function standSenden () {
  if (standUnterwegs) { standNochmal = true; return }
  standUnterwegs = true
  try {
    const antwort = await fetch(adresse('stand'), { method: 'POST', headers: { 'Content-Type': 'application/octet-stream' }, body: standBauen() })
    if (antwort.ok) {
      verbindungSetzen(null)
    } else {
      const e = await antwort.json().catch(() => ({}))
      verbindungSetzen({
        titel: 'R hat die Ansicht nicht übernommen',
        text: `${e.fehler ?? `Fehler ${antwort.status}`}. dav_tabelle_zeilen() bricht ab, bis eine gültige Ansicht ankommt.`
      })
    }
  } catch {
    verbindungVerloren()
  } finally {
    standUnterwegs = false
    if (standNochmal) { standNochmal = false; standSenden() }
  }
}

function standBauen () {
  const gesucht = !!zustand.anfrage?.begriffe.length
  const alle = !gesucht && !zustand.werte.size && !zustand.ki && !zustand.sortierung.length
  const kopf = new TextEncoder().encode(JSON.stringify({
    // Der Text, aus dem die Zeilen stammen; zustand.suchtext kann beim Tippen schon weiter sein
    suche: gesucht ? zustand.anfrage.text.trim() : '',
    werte: werteText(),
    ki: zustand.ki ? zustand.ki.expr : null,
    sortierung: sortierungText(),
    alle
  }))
  const ab = 4 + kopf.length + (4 - kopf.length % 4) % 4
  const zeilen = alle ? new Int32Array(0) : zustand.zeilen
  const puffer = new ArrayBuffer(ab + zeilen.length * 4)
  const sicht = new DataView(puffer)
  sicht.setUint32(0, kopf.length, true)
  new Uint8Array(puffer, 4, kopf.length).set(kopf)
  if (LE) new Int32Array(puffer, ab, zeilen.length).set(zeilen)
  else for (let i = 0; i < zeilen.length; i++) sicht.setInt32(ab + i * 4, zeilen[i], true)
  return puffer
}

function verbindungVerloren () {
  verbindungSetzen({
    titel: 'Keine Verbindung zu R',
    text: 'Suchen und Sortieren gehen weiter, aber dav_tabelle_zeilen() sieht diese Ansicht nicht. In R dav_tabelle() neu aufrufen.'
  })
}

function verbindungSetzen (neu) {
  if ((neu?.text ?? null) === (zustand.verbindung?.text ?? null)) return
  zustand.verbindung = neu
  filterleisteZeigen()
  if (neu) ansagen(`${neu.titel}. ${neu.text}`)
}

// Zurück im Fenster: R noch da? Zugleich wird diese Tabelle die zuletzt benutzte.
document.addEventListener('visibilitychange', () => { if (daten && document.visibilityState === 'visible') standMelden(true) })
window.addEventListener('focus', () => { if (daten) standMelden(true) })
// Seite zu, während Claude rechnet: R soll nicht umsonst weiterrechnen
window.addEventListener('pagehide', () => {
  if (zustand.kiLaeuft) fetch('ki_abbrechen', { method: 'POST', keepalive: true, headers: { 'Content-Type': 'application/json' }, body: '{}' }).catch(() => {})
})

// Helfer ----

function kopieren (text, bestaetigung) {
  const fertig = () => meldung(bestaetigung)
  if (navigator.clipboard?.writeText) {
    navigator.clipboard.writeText(text).then(fertig, () => kopierenAlt(text) && fertig())
  } else if (kopierenAlt(text)) {
    fertig()
  }
}

function kopierenAlt (text) {
  const feld = document.createElement('textarea')
  feld.value = text
  document.body.append(feld)
  feld.select()
  const ok = document.execCommand('copy')
  feld.remove()
  return ok
}

let meldungUhr
function meldung (text) {
  const m = $('meldung')
  m.textContent = text
  m.classList.add('sichtbar')
  clearTimeout(meldungUhr)
  meldungUhr = setTimeout(() => m.classList.remove('sichtbar'), 2200)
}

function sekunden (s) {
  return `${(s ?? 0).toFixed(1).replace('.', ',')} s`
}
