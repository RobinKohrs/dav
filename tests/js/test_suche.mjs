// Prüft Suche und Daten im Browser-Code: node tests/js/test_suche.mjs
// (auch mit TZ=America/New_York, TZ=UTC und TZ=Australia/Lord_Howe: die Ergebnisse dürfen nicht von der Zeitzone des Rechners abhängen)
import { laden, alleZeilen, binaer, zufall, module } from './lib.mjs'

let gut = 0
const fehler = []
function gleich (ist, soll, name) {
  const a = JSON.stringify(ist)
  const b = JSON.stringify(soll)
  if (a === b) gut++
  else fehler.push(`${name}\n   ist:  ${a}\n   soll: ${b}`)
}
function wahr (x, name) { gleich(!!x, true, name) }

async function tabelle (spec) { return laden(spec) }
function suche (t, q, spalte = 0, nurGenau = false) {
  const a = t.suche.anfrageLesen(q, t.d.spalten, nurGenau)
  const e = t.suche.suchen(t.d.spalten, alleZeilen(t.d.n), a)
  return { a, zeilen: Array.from(e.zeilen), texte: Array.from(e.zeilen).map(r => t.d.spalten[spalte].text(r)), hinweise: a.hinweise, punkte: Array.from(e.punkte), genau: e.genau }
}
const sek = (j, m, t, h, min) => Date.UTC(j, m - 1, t, h, min) / 1000
// Anzeige einer Zeitspalte; ein Fehler wird zum Text, damit die übrigen Tests weiterlaufen
async function zeigen (werte, tz) {
  const s = (await tabelle([{ name: 'z', typ: 'zeit', werte, tz }])).d.spalten[0]
  return werte.map((_, i) => { try { return s.text(i) } catch (e) { return `Fehler: ${e.message}` } })
}
const tag = iso => Date.parse(iso) / 864e5

// Tausenderpunkt, Leerzeichen, Dezimalkomma ----
{
  const t = await tabelle([
    { name: 'ort', typ: 'text', werte: ['Graz', 'Eisenstadt', 'Wien', 'Linz', 'Klein', null] },
    { name: 'einwohner', typ: 'zahl', werte: [291072, 1073, 2005760, 210165, 4999, null] },
    { name: 'temp', typ: 'zahl', werte: [-5, 5, 12, 3.5, 1000, -0.25] },
    { name: 'anteil', typ: 'zahl', werte: [0.1, 0.125, 0.5, 0.25, 0.75, 0.3] }
  ])
  gleich(suche(t, 'einwohner>5.000').texte, ['Graz', 'Wien', 'Linz'], '5.000 ist fünftausend')
  gleich(suche(t, 'einwohner>10.000').texte, ['Graz', 'Wien', 'Linz'], '10.000 ist zehntausend')
  gleich(suche(t, 'einwohner<5.000').texte, ['Eisenstadt', 'Klein'], '<5.000')
  gleich(suche(t, 'einwohner>10 000').texte, ['Graz', 'Wien', 'Linz'], '10 000 mit Leerzeichen')
  gleich(suche(t, 'einwohner>=291 072').texte, ['Graz', 'Wien'], 'geschütztes Leerzeichen wie in der Anzeige')
  gleich(suche(t, 'einwohner>=1.000.000').texte, ['Wien'], 'zwei Tausenderpunkte')
  gleich(suche(t, 'einwohner>210.165,5').texte, ['Graz', 'Wien'], 'Tausenderpunkt mit Komma')
  gleich(suche(t, 'temp>1.000', 2).texte, [], 'temp>1.000 heißt > 1000')
  gleich(suche(t, 'anteil>0.125', 3).texte, ['0,500', '0,250', '0,750', '0,300'], '0.125 bleibt ein Bruch')
  gleich(suche(t, 'temp>-0.250', 2).texte, ['5,00', '12,00', '3,50', '1\u00a0000,00'], 'negativer Bruch mit Punkt, 2 Stellen fest')
  gleich(suche(t, 'einwohner>5.000').a.begriffe[0].beschreibung, 'einwohner > 5\u00a0000', 'Beschreibung zeigt die verstandene Zahl')
  gleich(suche(t, 'einwohner>1,234.5').hinweise.length, 1, 'gemischte Schreibweise wird nicht still falsch gelesen')
  gleich(suche(t, 'einwohner>1,234.5').zeilen, [], 'gemischte Schreibweise filtert nichts durch')
  gleich(suche(t, 'einwohner>abc').hinweise, ['„einwohner>abc“: „abc“ ist keine Zahl (so geht es: 5000, 5.000 oder 3,5).'], 'keine Zahl: Hinweis')
  gleich(suche(t, 'graz 8010 8020').a.begriffe.map(b => b.wert), ['graz', '8010', '8020'], 'freie Zahlen werden nicht zusammengezogen')
  // Dezimalkomma in der freien Suche
  gleich(suche(t, '3,5', 2).texte, ['3,50'], 'freie Suche 3,5 findet 3.5')
  gleich(suche(t, 'temp:3,5', 2).texte, ['3,50'], 'temp:3,5')
  gleich(suche(t, 'temp=3,5', 2).texte, ['3,50'], 'temp=3,5')
  gleich(suche(t, '3.5', 2).texte, ['3,50'], 'freie Suche 3.5')
  wahr(t.suche.zelleTrifft(t.d.spalten[2], 3, suche(t, '3,5').a.begriffe), 'Zelle mit 3,5 wird markiert')
}

// Zeitzone der Spalte ----
{
  const wien = [sek(2024, 2, 29, 22, 30), sek(2024, 2, 29, 23, 30), sek(2024, 3, 1, 11, 0)] // Ortszeit 23:30, 00:30, 12:00
  const utc = [sek(2024, 3, 1, 8, 30), sek(2024, 3, 1, 9, 30), sek(2024, 3, 1, 10, 30)]
  const dst = [sek(2024, 3, 31, 0, 30), sek(2024, 3, 31, 1, 0), sek(2024, 10, 27, 0, 30), sek(2024, 10, 27, 1, 30)] // 01:30 MEZ, 03:00 MESZ, 02:30 MESZ, 02:30 MEZ
  const t = await tabelle([
    { name: 'zeit', typ: 'zeit', werte: wien, tz: 'Europe/Vienna' },
    { name: 'utc', typ: 'zeit', werte: utc, tz: 'UTC' },
    { name: 'nr', typ: 'zahl', werte: [1, 2, 3] }
  ])
  gleich([0, 1, 2].map(r => t.d.spalten[0].text(r)), ['2024-02-29 23:30:00', '2024-03-01 00:30:00', '2024-03-01 12:00:00'], 'Anzeige in Ortszeit')
  gleich(suche(t, 'zeit>=2024-03-01', 2).texte, ['2', '3'], 'zeit>=2024-03-01 in Wiener Zeit')
  gleich(suche(t, 'zeit<2024-03-01', 2).texte, ['1'], 'zeit<2024-03-01')
  gleich(suche(t, 'zeit=2024-03-01', 2).texte, ['2', '3'], 'zeit=2024-03-01 ist der ganze Tag')
  gleich(suche(t, 'zeit<=2024-02-29', 2).texte, ['1'], 'zeit<=2024-02-29 bis Tagesende')
  gleich(suche(t, 'zeit>2024-02-29', 2).texte, ['2', '3'], 'zeit>2024-02-29 ab dem nächsten Tag')
  gleich(suche(t, 'zeit>=2024-03-01 00:30', 2).texte, ['2', '3'], 'Datum und Uhrzeit ohne Anführung')
  gleich(suche(t, 'zeit>="2024-03-01 00:31"', 2).texte, ['3'], 'Datum und Uhrzeit in Anführung')
  gleich(suche(t, 'zeit=2024-03-01T00:30', 2).texte, ['2'], 'eine Minute')
  gleich(suche(t, 'zeit>=1.3.2024', 2).texte, ['2', '3'], 'österreichisches Datum')
  gleich(suche(t, 'utc>=2024-03-01T09:00', 2).texte, ['2', '3'], 'UTC-Spalte, Browser egal')
  gleich(suche(t, 'zeit>=2024-03-01').a.begriffe[0].beschreibung, 'zeit ab 2024-03-01 00:00:00 (Europe/Vienna)', 'Beschreibung Zeit')
  gleich(suche(t, 'zeit>2024-13-01').hinweise, ['„zeit>2024-13-01“: „2024-13-01“ ist keine Zeitangabe (so geht es: 2024-03-01 14:30 oder 2024-03-01).'], 'kein Datum: Hinweis')
  const d = await tabelle([{ name: 'zeit', typ: 'zeit', werte: dst, tz: 'Europe/Vienna' }])
  gleich([0, 1, 2, 3].map(r => d.d.spalten[0].text(r)), ['2024-03-31 01:30:00', '2024-03-31 03:00:00', '2024-10-27 02:30:00', '2024-10-27 02:30:00'], 'Sommerzeit-Anzeige')
  gleich(suche(d, 'zeit>=2024-03-31T03:00').zeilen, [1, 2, 3], 'Sprung im März')
  gleich(suche(d, 'zeit<2024-03-31T03:00').zeilen, [0], 'vor dem Sprung')
  gleich(suche(d, 'zeit=2024-03-31').zeilen, [0, 1], 'kurzer Tag im März')
  gleich(suche(d, 'zeit=2024-10-27').zeilen, [2, 3], 'langer Tag im Oktober')
  // Doppelte Stunde: 02:30 gibt es zweimal, = trifft beide, >= ab der ersten (wie R)
  gleich(suche(d, 'zeit=2024-10-27 02:30').zeilen, [2, 3], 'doppelte Stunde: = trifft beide')
  gleich(suche(d, 'zeit>=2024-10-27 02:30').zeilen, [2, 3], 'doppelte Stunde: >= ab der ersten')
  gleich(suche(d, 'zeit<2024-10-27 02:30').zeilen, [0, 1], 'doppelte Stunde: < vor der ersten')
}
{
  // Mit Uhrzeit ein Zeitpunkt wie in R: > 09:00 nimmt 09:00:30 mit
  const w = [sek(2024, 3, 1, 8, 59) + 59, sek(2024, 3, 1, 9, 0), sek(2024, 3, 1, 9, 0) + 30, sek(2024, 3, 1, 9, 1)]
  const t = await tabelle([{ name: 'utc', typ: 'zeit', werte: w, tz: 'UTC' }, { name: 'nr', typ: 'text', werte: ['1', '2', '3', '4'] }])
  gleich(suche(t, 'utc>2024-03-01 09:00', 1).texte, ['3', '4'], '> mit Uhrzeit wie R')
  gleich(suche(t, 'utc>=2024-03-01 09:00', 1).texte, ['2', '3', '4'], '>= mit Uhrzeit')
  gleich(suche(t, 'utc<=2024-03-01 09:00', 1).texte, ['1', '2'], '<= mit Uhrzeit wie R')
  gleich(suche(t, 'utc=2024-03-01 09:00', 1).texte, ['2', '3'], '= trifft die ganze Minute')
  gleich(suche(t, 'utc>2024-03-01 09:00').a.begriffe[0].beschreibung, 'utc nach 2024-03-01 09:00:00 (UTC)', 'Beschreibung > mit Uhrzeit')
  gleich(suche(t, 'utc>2024-02-29', 1).texte, ['1', '2', '3', '4'], 'Datum ohne Uhrzeit bleibt ein ganzer Tag')
  gleich(t.d.spalten[0].achse(w[0]), '2024-03-01', 'Achse in der Zeitzone der Spalte')
  const wien = await tabelle([{ name: 'z', typ: 'zeit', werte: [sek(2024, 2, 29, 23, 30)], tz: 'Europe/Vienna' }])
  gleich(wien.d.spalten[0].achse(sek(2024, 2, 29, 23, 30)), '2024-03-01', 'Achse: Wiener Datum, nicht UTC')
}
{
  // Santiago: Mitternacht fällt am 8.9.2024 aus, der Tag beginnt um 01:00 Ortszeit
  const w = [sek(2024, 9, 8, 3, 30), sek(2024, 9, 8, 4, 0), sek(2024, 9, 8, 4, 30)] // 23:30 am 7., 01:00 und 01:30 am 8.
  const t = await tabelle([{ name: 'z', typ: 'zeit', werte: w, tz: 'America/Santiago' }])
  gleich([0, 1, 2].map(r => t.d.spalten[0].text(r)), ['2024-09-07 23:30:00', '2024-09-08 01:00:00', '2024-09-08 01:30:00'], 'Santiago Anzeige')
  gleich(suche(t, 'z=2024-09-08').zeilen, [1, 2], 'Santiago: Tag nach der Lücke')
  gleich(suche(t, 'z=2024-09-07').zeilen, [0], 'Santiago: Vortag behält 23:30')
  gleich(suche(t, 'z>=2024-09-08 00:30').zeilen, [1, 2], 'Zeit in der Lücke: ab ihrem Ende')
  gleich(suche(t, 'z<=2024-09-08 00:30').zeilen, [0], 'Zeit in der Lücke: bis davor')
  gleich(suche(t, 'z>=2024-09-08 00:30').a.begriffe[0].beschreibung, 'z ab 2024-09-08 01:00:00 (America/Santiago)', 'Lücke: Beschreibung')
}
{
  // Tabelle der Zeitumstellungen: Umstellungen auf die Sekunde wie in R, dieselbe Anzeige wie je Stunde gerechnet
  const umst = [1711846799, 1711846800, 1729990799, 1729990800, 1712415599, 1712415600, 1728142199, 1728142200]
  const r = {
    'Europe/Vienna': ['2024-03-31 01:59:59', '2024-03-31 03:00:00', '2024-10-27 02:59:59', '2024-10-27 02:00:00', '2024-04-06 16:59:59', '2024-04-06 17:00:00', '2024-10-05 17:29:59', '2024-10-05 17:30:00'],
    'Australia/Lord_Howe': ['2024-03-31 11:59:59', '2024-03-31 12:00:00', '2024-10-27 11:59:59', '2024-10-27 12:00:00', '2024-04-07 01:59:59', '2024-04-07 01:30:00', '2024-10-06 01:59:59', '2024-10-06 02:30:00']
  }
  const z = zufall(17)
  const viele = Array.from({ length: 3000 }, () => Date.UTC(2024, 0, 1) / 1000 + Math.floor(z() * 366 * 86400) + (z() < 0.1 ? 0.5 : 0))
  for (const zone of Object.keys(r)) {
    const spec = [{ name: 'zeit', typ: 'zeit', werte: [...umst, ...viele], tz: zone }]
    const stunde = (await tabelle(spec)).d.spalten[0]
    const jeStunde = Array.from({ length: stunde.n }, (_, i) => stunde.text(i))
    const s = (await tabelle(spec)).d.spalten[0]
    const formatToParts = Intl.DateTimeFormat.prototype.formatToParts
    let abfragen = 0
    Intl.DateTimeFormat.prototype.formatToParts = function (...a) { abfragen++; return formatToParts.apply(this, a) }
    s.ortszeiten()
    Intl.DateTimeFormat.prototype.formatToParts = formatToParts
    wahr(abfragen < 1000, `${zone}: Ortszeiten aus der Tabelle, ${abfragen} Abfragen bei Intl`)
    const ausTabelle = Array.from({ length: s.n }, (_, i) => s.text(i))
    gleich(ausTabelle.slice(0, 8), r[zone], `${zone}: Umstellungen auf die Sekunde wie R`)
    gleich(ausTabelle.filter((x, i) => x !== jeStunde[i]).length, 0, `${zone}: Tabelle zeigt dasselbe wie je Stunde`)
  }
  const lh = await tabelle([{ name: 'zeit', typ: 'zeit', werte: [...umst, ...viele], tz: 'Australia/Lord_Howe' }])
  gleich(suche(lh, 'zeit=2024-04-07').zeilen.filter(i => i < 8), [4, 5], 'Lord Howe: halbe Stunde doppelt, Tag wie R')
  gleich(suche(lh, 'zeit>=2024-04-07 01:45').zeilen.filter(i => i < 8), [2, 3, 4, 5, 6, 7], 'Lord Howe: doppelte Zeit ab der ersten wie R')
}
{
  // Tabelle stückweise im Hintergrund, über 30 Jahre: dieselbe Anzeige wie je Stunde
  const z = zufall(19)
  const werte = Array.from({ length: 8000 }, () => Date.UTC(1995, 0, 1) / 1000 + Math.floor(z() * 30 * 365.25 * 86400))
  const t = await tabelle([{ name: 'zeit', typ: 'zeit', werte, tz: 'Europe/Vienna' }])
  const s = t.d.spalten[0]
  const jeStunde = werte.map((_, i) => s.text(i))
  let stuecke = 0
  globalThis.requestIdleCallback = f => setTimeout(() => { stuecke++; f({ timeRemaining: () => 1 }) }, 0)
  await t.daten.suchindexImHintergrund(t.d.spalten)
  delete globalThis.requestIdleCallback
  wahr(stuecke > 3, `Hintergrund in ${stuecke} Stücken`)
  gleich(werte.map((_, i) => s.text(i)).filter((x, i) => x !== jeStunde[i]).length, 0, '30 Jahre: Tabelle aus dem Hintergrund zeigt dasselbe wie je Stunde')
  gleich(suche(t, 'zeit=2024-03-31').zeilen.length, jeStunde.filter(x => x.startsWith('2024-03-31')).length, '30 Jahre: Tag findet, was angezeigt wird')
}
{
  // Wenige verschiedene Stunden: je Stunde statt Tabelle; Umstellung mitten in der Stunde per Halbierung. Erwartet aus R.
  const zaehlen = s => {
    const formatToParts = Intl.DateTimeFormat.prototype.formatToParts
    let abfragen = 0
    Intl.DateTimeFormat.prototype.formatToParts = function (...a) { abfragen++; return formatToParts.apply(this, a) }
    s.ortszeiten()
    Intl.DateTimeFormat.prototype.formatToParts = formatToParts
    return abfragen
  }
  // 1. Juli 1025, 1500, 1892, 1893, 2024 und die Umstellung von Wiener Ortszeit (LMT) auf MEZ 1893
  const wien = [-29805667200, -14816131200, -2445724800, -2414188800, 1719792000, -2422055122, -2422055121, -2422055120]
  const jahre = Array.from({ length: 40000 }, (_, i) => Date.UTC(1025 + i % 1000, 6, 1) / 1000)
  const t = await tabelle([{ name: 'zeit', typ: 'zeit', werte: [...wien, ...jahre], tz: 'Europe/Vienna' }])
  const s = t.d.spalten[0]
  const abfragen = zaehlen(s)
  wahr(abfragen < 2100, `1000 Jahre je 40 mal: je Stunde gerechnet, ${abfragen} Abfragen bei Intl`)
  gleich(wien.map((_, i) => s.text(i)), ['1025-07-01 01:05:21', '1500-07-01 01:05:21', '1892-07-01 01:05:21', '1893-07-01 01:00:00', '2024-07-01 02:00:00', '1893-03-31 23:59:59', '1893-03-31 23:54:39', '1893-03-31 23:54:40'], 'je Stunde: Wiener Ortszeit bis 1893 auf die Sekunde wie R')
  gleich(suche(t, 'zeit=1500-07-01').zeilen.length, 41, 'je Stunde: Tag wie R')
  gleich(suche(t, 'zeit<1893-04-01 00:00').zeilen.length, 34726, 'je Stunde: Zeitpunkt an der Umstellung 1893 wie R')
  // St. John's stellt um 05:30 UTC um, 36 000 Werte in dieser Stunde
  const sj = [1710046800, 1710048599, 1710048600, 1710048600.5, 1710050399]
  const stunde = Array.from({ length: 36000 }, (_, i) => 1710046800 + i / 10)
  const j = await tabelle([{ name: 'zeit', typ: 'zeit', werte: [...sj, ...stunde], tz: 'America/St_Johns' }])
  const js = j.d.spalten[0]
  const n = zaehlen(js)
  wahr(n < 100, `Umstellung mitten in der Stunde: ${n} Abfragen bei Intl, nicht je Wert`)
  gleich(sj.map((_, i) => js.text(i)), ['2024-03-10 01:30:00', '2024-03-10 01:59:59', '2024-03-10 03:00:00', '2024-03-10 03:00:00', '2024-03-10 03:29:59'], 'St. John\'s: Umstellung mitten in der Stunde wie R')
  gleich(suche(j, 'zeit<2024-03-10 03:00').zeilen.length, 18002, 'St. John\'s: Zeitpunkt nach der Lücke wie R')
  gleich(suche(j, 'zeit=2024-03-10').zeilen.length, 36005, 'St. John\'s: Tag wie R')
}
{
  // POSIX-Zonen wie in R: GMT+1 ist UTC-1, UTC-3 ist UTC+3; eine unbekannte Zone zeigt UTC und sagt das
  const w = [1705314600, 1705318200, 1705361400, 1705365000]
  const t = await tabelle([
    { name: 'g', typ: 'zeit', werte: w, tz: 'GMT+1' },
    { name: 'k', typ: 'zeit', werte: w, tz: 'UTC-3' },
    { name: 'u', typ: 'zeit', werte: w, tz: 'Unbekannt/Zone' }
  ])
  const [g, k, u] = t.d.spalten
  gleich(w.map((_, i) => g.text(i)), ['2024-01-15 09:30:00', '2024-01-15 10:30:00', '2024-01-15 22:30:00', '2024-01-15 23:30:00'], 'GMT+1 wie R')
  gleich(w.map((_, i) => k.text(i)), ['2024-01-15 13:30:00', '2024-01-15 14:30:00', '2024-01-16 02:30:00', '2024-01-16 03:30:00'], 'UTC-3 wie R')
  gleich(suche(t, 'g>=2024-01-15 10:00').zeilen, [1, 2, 3], 'GMT+1: Zeitpunkt wie R')
  gleich(suche(t, 'g=2024-01-15').zeilen, [0, 1, 2, 3], 'GMT+1: Tag wie R')
  gleich(suche(t, 'k<2024-01-16').zeilen, [0, 1], 'UTC-3: vor dem Tag wie R')
  gleich(suche(t, 'k>=2024-01-16 02:30').zeilen, [2, 3], 'UTC-3: Zeitpunkt wie R')
  gleich([g.tz, k.tz, u.tz], ['GMT+1', 'UTC-3', 'Unbekannt/Zone · unbekannt, gezeigt in UTC'], 'Zone im Spaltenkopf, unbekannte mit Hinweis')
  gleich(w.map((_, i) => u.text(i)), ['2024-01-15 10:30:00', '2024-01-15 11:30:00', '2024-01-15 23:30:00', '2024-01-16 00:30:00'], 'unbekannte Zone: UTC')
  gleich(suche(t, 'u>=2024-01-15 11:00').a.begriffe[0].beschreibung, 'u ab 2024-01-15 11:00:00 (UTC)', 'unbekannte Zone: Filter sagt UTC')
  gleich(suche(t, 'g>=2024-01-15 10:00').a.begriffe[0].beschreibung, 'g ab 2024-01-15 10:00:00 (GMT+1)', 'POSIX-Zone im Filter')
  const { typText } = await import(new URL('../../inst/dav_tabelle/tabelle.js', import.meta.url).href)
  gleich([typText(g), typText(u)], ['zeitpunkt · GMT+1', 'zeitpunkt · Unbekannt/Zone · unbekannt, gezeigt in UTC'], 'Spaltenkopf')
  // +01:00 kennt Intl als UTC+1, R liest es anders: unbekannt, gezeigt in UTC
  const o = await tabelle(['+01:00', '-05', '+0530', '1'].map((tz, i) => ({ name: `o${i}`, typ: 'zeit', werte: w, tz })))
  gleich(o.d.spalten.map(s => s.tz.endsWith('unbekannt, gezeigt in UTC')), [true, true, true, true], 'Zonen als Abstand: unbekannt')
  gleich(o.d.spalten[0].text(0), '2024-01-15 10:30:00', 'Zone als Abstand: UTC')
}
{
  // Jahre, die R nicht mehr richtig zeigt, stehen als Zahl da: davor NA, danach läuft das Jahr über
  const ersterTag = j => { const k = Math.floor((j - 2000) / 400); return Date.UTC(j - 400 * k, 0, 1) / 864e5 + k * 146097 }
  const tage = [ersterTag(-2147481747) - 1, ersterTag(-2147481747), ersterTag(2147483648) - 1, ersterTag(2147483648)]
  const t = await tabelle([{ name: 'tag', typ: 'datum', werte: tage }])
  const s = t.d.spalten[0]
  gleich(tage.map((_, i) => s.text(i)), [String(tage[0]), '-2147481747-01-01', '2147483647-12-31', String(tage[3])], 'Jahresgrenzen wie R')
}
{
  // Jahr 0 und davor wie in R: 0000 ist 1 v. Chr., davor -001
  const w = [-58998369600, -62122572000, -62154129600, -62185687200, -62217244800]
  const t = await tabelle([
    { name: 'utc', typ: 'zeit', werte: w, tz: 'UTC' },
    { name: 'wien', typ: 'zeit', werte: w, tz: 'Europe/Vienna' },
    { name: 'tag', typ: 'datum', werte: [-719162, -719163, -719529, -719528, 0] }
  ])
  const [utc, wien, tg] = t.d.spalten
  gleich(w.map((_, i) => utc.text(i)), ['0100-06-01 12:00:00', '0001-05-31 18:00:00', '0000-05-31 12:00:00', '-001-06-01 06:00:00', '-002-06-01 00:00:00'], 'UTC vor Christus wie R')
  gleich(w.map((_, i) => wien.text(i)), ['0100-06-01 13:05:21', '0001-05-31 19:05:21', '0000-05-31 13:05:21', '-001-06-01 07:05:21', '-002-06-01 01:05:21'], 'Wien (Ortszeit vor 1893) vor Christus wie R')
  gleich([0, 1, 2].map(i => tg.text(i)), ['0001-01-01', '0000-12-31', '-001-12-31'], 'Datum vor Christus wie R')
  gleich(suche(t, 'utc<0001-01-01').zeilen, [2, 3, 4], 'Vergleich vor dem Jahr 1 wie R')
  gleich(suche(t, 'utc=0000-05-31').zeilen, [2], 'Tag im Jahr 0 wie R')
  gleich(suche(t, 'wien>=0000-05-31 13:05').zeilen, [0, 1, 2], 'Zeitpunkt im Jahr 0 in Wien wie R')
  gleich(suche(t, 'wien<0000-05-31 13:06').zeilen, [2, 3, 4], 'vor einem Zeitpunkt im Jahr 0 wie R')
  gleich(Array.from(t.daten.sortieren(t.d.spalten, alleZeilen(5), [{ spalte: 1, richtung: 'auf' }])), [4, 3, 2, 1, 0], 'sortieren vor Christus wie order() in R')
  gleich(Array.from(t.daten.sortieren(t.d.spalten, alleZeilen(5), [{ spalte: 1, richtung: 'ab' }])), [0, 1, 2, 3, 4], 'absteigend')
}
{
  // Jenseits von Date (±8,64e12 s) wie in R, mit den Regeln der Zone; wo R NA zeigt, bleibt die Zahl stehen
  const utc = [8.64e12, 1e13 + 0.5, -1e13 - 0.5, 1e15, 6.7e16, 6.8e16]
  const wien = [8.64e12 - 3600, 1e13, 1e16, -1e13, -6.7e16] // -6,7e16: über 2^53 mit ungeradem Abstand (Ortszeit +1:05:21)
  const lh = [1e13, 1e16]
  gleich(await zeigen(utc, 'UTC'), ['275760-09-13 00:00:00', '318857-05-20 17:46:40', '-314918-08-13 06:13:19', '31690708-07-05 01:46:40', '2123147449-12-15 23:06:40', '68000000000000000'], 'UTC jenseits von Date wie R')
  gleich(await zeigen(wien, 'Europe/Vienna'), ['275760-09-13 01:00:00', '318857-05-20 19:46:40', '316889355-01-25 18:46:40', '-314918-08-13 07:18:41', '-2123143510-01-16 01:58:41'], 'Wien jenseits von Date: Sommerzeit und Ortszeit wie R')
  gleich(await zeigen(lh, 'Australia/Lord_Howe'), ['318857-05-21 04:16:40', '316889355-01-26 04:46:40'], 'Lord Howe jenseits von Date wie R')
  const tg = (await tabelle([{ name: 'tag', typ: 'datum', werte: [1e9, -1e9, 2.5e10, 1e12] }])).d.spalten[0]
  gleich([0, 1, 2, 3].map(i => tg.text(i)), ['2739877-01-03', '-2735938-12-29', '68449645-03-05', '1000000000000'], 'Datum jenseits von Date wie R')
  // Suchen, Sortieren, Achse und Hintergrund laufen durch, Zeilen wie in R
  const w = [1709290800, 1e13, -1e13, 6.8e16, -0.00001]
  try {
    const t = await tabelle([{ name: 'zeit', typ: 'zeit', werte: w, tz: 'Europe/Vienna' }])
    const s = t.d.spalten[0]
    gleich(w.map((_, i) => s.text(i)), ['2024-03-01 12:00:00', '318857-05-20 19:46:40', '-314918-08-13 07:18:41', '68000000000000000', '1970-01-01 00:59:59'], 'Rand: Anzeige wie R')
    gleich(suche(t, 'zeit>2024-03-01').zeilen, [1, 3], 'Rand: nach einem Tag wie R')
    gleich(suche(t, 'zeit<0001-01-01').zeilen, [2], 'Rand: vor dem Jahr 1 wie R')
    gleich(suche(t, 'zeit<1970-01-01 01:00').zeilen, [2, 4], 'Rand: vor einem Zeitpunkt wie R')
    gleich(suche(t, 'zeit=1970-01-01').zeilen, [4], 'Rand: Tag wie R')
    gleich(suche(t, '318857').zeilen, [1], 'Rand: freie Suche findet, was man sieht')
    gleich(Array.from(t.daten.sortieren(t.d.spalten, alleZeilen(5), [{ spalte: 0, richtung: 'auf' }])), [2, 4, 0, 1, 3], 'Rand: sortieren wie order() in R')
    gleich([s.achse(1e13), s.achse(6.8e16)], ['318857-05-20', '68000000000000000'], 'Rand: Achse')
    await t.daten.suchindexImHintergrund(t.d.spalten, { sofort: true })
    gleich(suche(t, 'zeit>2024-03-01').zeilen, [1, 3], 'Rand: nach dem Hintergrund gleich')
  } catch (e) { gleich(`Fehler: ${e.message}`, null, 'Rand: Suchen, Sortieren und Hintergrund ohne Fehler') }
}
{
  // Ein ferner Ausreißer: die übrigen Werte bleiben in der Tabelle der Zeitumstellungen, dieselbe Anzeige wie je Stunde
  const z = zufall(23)
  const werte = Array.from({ length: 3000 }, () => Date.UTC(2024, 0, 1) / 1000 + Math.floor(z() * 366 * 86400))
  werte.push(1e13)
  const spec = [{ name: 'zeit', typ: 'zeit', werte, tz: 'Europe/Vienna' }]
  const jeStunde = await zeigen(werte, 'Europe/Vienna')
  const s = (await tabelle(spec)).d.spalten[0]
  const formatToParts = Intl.DateTimeFormat.prototype.formatToParts
  let abfragen = 0
  Intl.DateTimeFormat.prototype.formatToParts = function (...a) { abfragen++; return formatToParts.apply(this, a) }
  try { s.ortszeiten() } catch (e) { abfragen = `Fehler: ${e.message}` }
  Intl.DateTimeFormat.prototype.formatToParts = formatToParts
  wahr(abfragen < 1000, `Ausreißer: Ortszeiten aus der Tabelle, ${abfragen} Abfragen bei Intl`)
  const ausTabelle = werte.map((_, i) => { try { return s.text(i) } catch (e) { return `Fehler: ${e.message}` } })
  gleich(ausTabelle.filter((x, i) => x !== jeStunde[i]).length, 0, 'Ausreißer: Tabelle zeigt dasselbe wie je Stunde')
  gleich(ausTabelle[3000], '318857-05-20 19:46:40', 'Ausreißer wie R')
}
{
  // Über 2^53 in der Stunde einer Umstellung (Wien, Jahr 300 000 000 wie 2000): im eigenen Prozess, falls die Halbierung hängt
  const { spawnSync } = await import('node:child_process')
  const code = `import { laden } from ${JSON.stringify(new URL('./lib.mjs', import.meta.url).href)}
const w = [9467023440126600, 9467023440128398, 9467023440128400, 9467023440128402]
const s = (await laden([{ name: 'z', typ: 'zeit', werte: w, tz: 'Europe/Vienna' }])).d.spalten[0]
console.log(JSON.stringify(w.map((_, i) => s.text(i))))`
  const r = spawnSync(process.execPath, ['--input-type=module', '-e', code], { timeout: 20000, encoding: 'utf8' })
  gleich(r.status === 0 ? JSON.parse(r.stdout) : `Abbruch: ${r.signal ?? r.stderr}`, ['300000000-03-26 01:30:00', '300000000-03-26 01:59:58', '300000000-03-26 03:00:00', '300000000-03-26 03:00:02'], 'über 2^53 an der Umstellung wie R, ohne Hängen')
}
{
  // Bruchteile vor 1970 abgeschnitten wie in R, auch knapp vor Mitternacht und vor einer Umstellung
  gleich(await zeigen([-0.00001, -86400.00001], 'UTC'), ['1969-12-31 23:59:59', '1969-12-30 23:59:59'], 'Bruchteil vor 1970 in UTC wie R')
  gleich(await zeigen([-1633280400.00001, -2717650800.00001], 'America/New_York'), ['1918-03-31 01:59:59', '1883-11-18 12:03:57'], 'Bruchteil vor Umstellung in New York wie R')
  gleich(await zeigen([-86400.0004], 'Europe/Vienna'), ['1969-12-31 00:59:59'], 'Bruchteil vor 1970 in Wien wie R')
}
{
  const t = await tabelle([{ name: 'x', typ: 'zahl', werte: [1, 2 ** 53 + 2, Infinity] }])
  gleich(suche(t, 'x>inf').a.begriffe[0].beschreibung, 'x > Inf', 'Inf statt Infinity')
  gleich(t.d.spalten[0].textGenau(1), '9\u00a0007\u00a0199\u00a0254\u00a0740\u00a0994', 'über 2^53 exakt')
  gleich(suche(t, '-').a.begriffe, [], 'einzelnes Minus filtert noch nicht')
}
{
  const t = await tabelle([{ name: 'Name der Gemeinde', typ: 'text', werte: ['Graz', 'Wien'] }, { name: 'Gemeinde', typ: 'text', werte: ['Wien', 'Graz'] }])
  gleich(suche(t, 'name der gemeinde:graz').texte, ['Graz'], 'ganzer Name vor Spalte wie das letzte Wort')
}
{
  const t = await tabelle([{ name: 'gross', typ: 'zahl', werte: [1.7976931348623157e308, 1, 2] }])
  gleich(t.d.spalten[0].textGenau(0), '1,7976931348623157e+308', 'double.xmax genau, nicht Infinity')
  gleich(t.d.spalten[0].text(0), '1,798e+308', 'double.xmax in der Zelle')
}

// Teildatum ----
{
  const t = await tabelle([
    { name: 'datum', typ: 'datum', werte: ['2023-06-15', '2023-01-01', '2024-01-01', '2022-12-31', '2023-12-31', null].map(x => x && tag(x)) },
    { name: 'bundesland', typ: 'text', werte: ['Tirol', 'Wien', 'Wien', 'Salzburg', 'Tirol', 'Wien'] },
    { name: 'aktiv', typ: 'logisch', werte: [true, false, null, true, true, false] }
  ])
  const d = q => suche(t, q).texte
  gleich(d('datum=2023-06'), ['2023-06-15'], 'datum=2023-06 ist der Monat')
  gleich(d('datum=2023'), ['2023-06-15', '2023-01-01', '2023-12-31'], 'datum=2023 ist das Jahr')
  gleich(d('datum<=2023'), ['2023-06-15', '2023-01-01', '2022-12-31', '2023-12-31'], 'datum<=2023 bis Jahresende')
  gleich(d('datum>2023'), ['2024-01-01'], 'datum>2023 ab 2024')
  gleich(d('datum<2023'), ['2022-12-31'], 'datum<2023')
  gleich(d('datum>=2023-06'), ['2023-06-15', '2024-01-01', '2023-12-31'], 'datum>=2023-06')
  gleich(d('datum!=2023'), ['2024-01-01', '2022-12-31'], 'datum!=2023, NA bleibt draußen')
  gleich(d('datum>13.6.2023'), ['2023-06-15', '2024-01-01', '2023-12-31'], 'österreichisches Datum')
  gleich(d('datum=15.06.2023'), ['2023-06-15'], 'österreichisches Datum mit Nullen')
  gleich(suche(t, 'datum<=2023').a.begriffe[0].beschreibung, 'datum bis 2023-12-31', 'Beschreibung Jahr')
  gleich(suche(t, 'datum=2023-06').a.begriffe[0].beschreibung, 'datum von 2023-06-01 bis 2023-06-30', 'Beschreibung Monat')
  gleich(suche(t, 'datum>13.13.2017').hinweise, ['„datum>13.13.2017“: „13.13.2017“ ist kein Datum (so geht es: 2023-03-13, 13.3.2023, 2023-03 oder 2023).'], 'ungültiges Datum: Hinweis')
  gleich(suche(t, 'datum>13.13.2017').zeilen, [], 'ungültiges Datum: keine Zeile')
  gleich(suche(t, 'datum>2023-02-30').hinweise.length, 1, '30. Februar gibt es nicht')
  gleich(suche(t, 'bundesland>m').hinweise, ['„bundesland>m“: Text lässt sich nur mit = oder != vergleichen, Teile findet bundesland:wort.'], 'Text mit >: Hinweis')
  gleich(suche(t, 'bundesland>m').zeilen, [], 'Text mit >: keine Zeile')
  gleich(suche(t, 'aktiv>0').hinweise, ['„aktiv>0“: Bei aktiv geht nur = oder != mit TRUE oder FALSE.'], 'ja/nein mit >: Hinweis')
  gleich(d('aktiv=ja'), ['2023-06-15', '2022-12-31', '2023-12-31'], 'aktiv=ja')
  gleich(d('bundesland=tirol'), ['2023-06-15', '2023-12-31'], 'bundesland=tirol')
  gleich(suche(t, 'bundesland=tirl').hinweise, ['„bundesland=tirl“: „tirl“ kommt in „bundesland“ nicht vor.'], 'Wert gibt es nicht: Hinweis')
  gleich(suche(t, '-datum>2023').texte, ['2023-06-15', '2023-01-01', '2022-12-31', '2023-12-31', null], 'Ausschluss eines Vergleichs')
  gleich(suche(t, 'datum>').zeilen.length, 6, 'halb getippt filtert nichts')
  gleich(suche(t, 'datum>').hinweise, [], 'halb getippt: kein Hinweis')
}

// Ausschluss ----
{
  const t = await tabelle([{ name: 'ort', typ: 'text', werte: ['Wien', 'Wies', 'Graz', 'Wiener Neustadt', 'Linz', 'Weinviertel', 'Wieselburg', 'Gmünd'] }])
  gleich(suche(t, '-wien').texte, ['Wies', 'Graz', 'Linz', 'Weinviertel', 'Wieselburg', 'Gmünd'], '-wien wirft nur Zeilen mit „wien“ weg')
  const w = suche(t, 'wien')
  gleich(Array.from(t.daten.nachPunkten(Int32Array.from(w.zeilen), Float32Array.from(w.punkte))).slice(0, 2).map(r => t.d.spalten[0].text(r)), ['Wien', 'Wiener Neustadt'], 'positive Suche bleibt unscharf, genaue zuerst')
  wahr(suche(t, 'wien').texte.includes('Wies'), 'positive Suche findet Wies mit Tippfehler')
}
{
  const t = await tabelle([{ name: 'wert', typ: 'zahl', werte: [-1.25, 1.25, 3, -7, 12.5] }])
  gleich(suche(t, '"-1,25"').texte, ['-1,25'], '"-1,25" sucht die negative Zahl')
  gleich(suche(t, '-"1,25"').texte, ['3,00', '-7,00', '12,50'], '-"1,25" schließt aus')
  gleich(suche(t, '-7').texte, ['-1,25', '1,25', '3,00', '12,50'], '-7 schließt aus')
  gleich(suche(t, 'wert>-2').texte, ['-1,25', '1,25', '3,00', '12,50'], 'negative Zahl im Vergleich')
}
{
  const t = await tabelle([{ name: 'ort', typ: 'text', werte: ['Graz 2023', 'Graz 2024', 'Wien 2023'] }])
  gleich(suche(t, 'graz -2023').texte, ['Graz 2024'], '-2023 schließt das Jahr aus')
  gleich(suche(t, '-2023').a.begriffe[0].ausschluss, true, '-2023 ist ein Ausschluss')
}
{
  // Letztes Wort ist nur der Anfang einer anderen Spalte: der Name mit Leerzeichen gewinnt
  const t = await tabelle([
    { name: 'Name der Gemeinde', typ: 'text', werte: ['Graz', 'Linz', 'Wien'] },
    { name: 'Gemeindekennziffer', typ: 'zahl', werte: [60101, 40101, 90001] },
    { name: 'Anteil Frauen', typ: 'zahl', werte: [0.52, 0.49, 0.51] },
    { name: 'Frauenanteil', typ: 'zahl', werte: [0.1, 0.9, 0.2] }
  ])
  gleich(suche(t, 'name der gemeinde:graz').texte, ['Graz'], 'Name mit Leerzeichen vor Spaltenanfang')
  gleich(suche(t, 'anteil frauen>0,5').texte, ['Graz', 'Wien'], 'Anteil Frauen, nicht Frauenanteil')
}

// Spaltennamen ----
{
  const t = await tabelle([
    { name: 'Name', typ: 'text', werte: ['A', 'B', 'C'] },
    { name: 'Einwohner 2022', typ: 'zahl', werte: [100, 9000, 20000] },
    { name: 'Einwohner 2023', typ: 'zahl', werte: [20000, 100, 9000] },
    { name: 'Schüler:innen', typ: 'zahl', werte: [50, 150, 250] },
    { name: 'bundesland', typ: 'text', werte: ['Tirol', 'Wien', 'Graz'] }
  ])
  const r = suche(t, 'einwohner>5000')
  gleich(r.zeilen, [], 'mehrdeutiger Anfang wählt keine Spalte')
  gleich(r.hinweise, ['„einwohner>5000“: Spalte „einwohner“ ist nicht eindeutig („Einwohner 2022“, „Einwohner 2023“).'], 'mehrdeutig: Hinweis')
  gleich(suche(t, 'einwohner_2023>5000').texte, ['A', 'C'], 'einwohner_2023')
  gleich(suche(t, 'einwohner2023>5000').texte, ['A', 'C'], 'einwohner2023')
  gleich(suche(t, '"einwohner 2023">5000').texte, ['A', 'C'], '"einwohner 2023" in Anführung')
  gleich(suche(t, '"Einwohner 2022">=9.000').texte, ['B', 'C'], 'Anführung mit Tausenderpunkt')
  gleich(suche(t, 'schüler:innen>100').texte, ['B', 'C'], 'Name mit Doppelpunkt')
  gleich(suche(t, 'schüler:innen>100').hinweise, [], 'Name mit Doppelpunkt: kein Hinweis')
  gleich(suche(t, 'bundes:tirol').texte, ['A'], 'eindeutiger Anfang')
  gleich(suche(t, 'einwohner 2023>5000').texte, ['A', 'C'], 'Name mit Leerzeichen ohne Anführung')
  gleich(suche(t, 'einwohner 2023>5000').a.begriffe.length, 1, 'Name mit Leerzeichen: ein Begriff')
  gleich(suche(t, 'tirol einwohner 2023>5000').texte, ['A'], 'Wort davor bleibt ein eigener Begriff')
  gleich(suche(t, '-einwohner 2023>5000').texte, ['B'], 'Ausschluss mit Leerzeichen-Name')
  gleich(suche(t, 'einwohner 2023:9000').texte, ['C'], 'Leerzeichen-Name mit Doppelpunkt')
  // unbekannte Spalte
  gleich(suche(t, 'bezirk:graz').hinweise, ['„bezirk:graz“: Spalte „bezirk“ gibt es nicht, gesucht wird der ganze Text.'], 'unbekannte Spalte mit :')
  gleich(suche(t, 'einw>5.000').hinweise.length, 1, 'einw ist mehrdeutig')
  gleich(suche(t, 'bezirk>5.000').hinweise, ['„bezirk>5.000“: Spalte „bezirk“ gibt es nicht.'], 'unbekannte Spalte mit >')
  gleich(suche(t, 'graz').hinweise, [], 'normales Wort: kein Hinweis')
  gleich(suche(t, '10:30').hinweise, [], 'Uhrzeit ist keine Spalte')
}
{
  // Minus gehört nur vorne zu einem Namen mit Leerzeichen
  const spec = [
    { name: 'ort', typ: 'text', werte: ['Einwohner Wien', 'Einwohner Graz', 'Linz'] },
    { name: 'Einwohner 2022', typ: 'zahl', werte: [100, 6000, 300] },
    { name: '2022', typ: 'zahl', werte: [1, 9000, 3] }
  ]
  const t = await tabelle(spec)
  const verstanden = q => suche(t, q).a.begriffe.map(b => (b.ausschluss ? 'NICHT ' : '') + (b.beschreibung ?? b.wert))
  gleich(suche(t, '- einwohner 2022>5000').zeilen, [1], 'einzelnes Minus vor einem Namen filtert nichts')
  gleich(verstanden('- einwohner 2022>5000'), ['Einwohner 2022 > 5 000'], 'einzelnes Minus: Name ohne Ausschluss')
  gleich(suche(t, 'einwohner -2022>5000').zeilen, [0], 'Wort und Ausschluss mit Spalte 2022')
  gleich(verstanden('einwohner -2022>5000'), ['einwohner', 'NICHT 2022 > 5 000'], 'Minus im zweiten Wort verbindet nicht')
  gleich(verstanden('-einwohner 2022>5000'), ['NICHT Einwohner 2022 > 5 000'], 'Minus vorne schließt den ganzen Namen aus')
  gleich(suche(t, 'graz -einwohner 2022>5000').zeilen, [], 'Wort, dann Ausschluss mit Namen')
  gleich(verstanden('einwohner 2022>5000 -"'), ['Einwohner 2022 > 5\u00a0000'], 'halb getipptes -" am Ende filtert nichts')
  gleich(verstanden('einwohner - 2022>5000'), ['einwohner', '2022 > 5\u00a0000'], 'einzelnes Minus in der Mitte verbindet nicht')
  const ohne2022 = await tabelle(spec.slice(0, 2))
  gleich(suche(ohne2022, 'einwohner -2022>5000').zeilen, [0, 1], 'ohne Spalte 2022: Wort und ausgeschlossener Text')
}
{
  // Minus mitten im Namen geht, wenn der Name genau so heißt
  const t = await tabelle([
    { name: 'ort', typ: 'text', werte: ['Graz', 'Wien', 'Linz'] },
    { name: 'Bevölkerung - Veränderung', typ: 'zahl', werte: [1, 7, 3] },
    { name: 'Veränderung', typ: 'zahl', werte: [9, 9, 9] },
    { name: 'Bodentemperatur -10 cm', typ: 'zahl', werte: [6, 2, 8] }
  ])
  const verstanden = q => suche(t, q).a.begriffe.map(b => (b.ausschluss ? 'NICHT ' : '') + (b.beschreibung ?? b.wert))
  gleich(suche(t, 'bevölkerung - veränderung>5').texte, ['Wien'], 'einzelnes Minus im genauen Namen')
  gleich(suche(t, 'bevölkerung - veränderung>5').hinweise, [], 'einzelnes Minus im genauen Namen: kein Hinweis')
  gleich(suche(t, 'bodentemperatur -10 cm>5').texte, ['Graz', 'Linz'], 'Wort mit Minus im genauen Namen')
  gleich(verstanden('-bevölkerung - veränderung>5'), ['NICHT Bevölkerung - Veränderung > 5'], 'Minus vorne schließt den genauen Namen aus')
  gleich(verstanden('wien bevölkerung - veränderung>5'), ['wien', 'Bevölkerung - Veränderung > 5'], 'Wort davor bleibt eigener Begriff')
  gleich(verstanden('bodentemperatur -10cm>5'), ['bodentemperatur', 'NICHT 10cm>5'], 'mit Minus nur der genaue Name, nicht ohne Leerzeichen')
}
{
  // Wortzahl auch an - _ . gezählt: Pkw-Bestand 2023 tippt man als pkw bestand 2023
  const pkw = await tabelle([
    { name: 'bezirk', typ: 'text', werte: ['A', 'B', 'C'] },
    { name: 'Pkw-Bestand 2023', typ: 'zahl', werte: [100, 2000, 3000] }
  ])
  gleich(suche(pkw, 'pkw bestand 2023>1000').texte, ['B', 'C'], 'Bindestrich im Namen, getippt mit Leerzeichen')
  gleich(suche(pkw, 'pkw bestand 2023>1000').a.begriffe.length, 1, 'Bindestrich im Namen: ein Begriff')
  const t = await tabelle([
    { name: 'bezirk', typ: 'text', werte: ['A', 'B', 'C'] },
    { name: 'Anteil_Frauen in Prozent', typ: 'zahl', werte: [55, 40, 60] },
    { name: 'Anteil der Frauen_in_Prozent', typ: 'zahl', werte: [45, 52, 51] }
  ])
  gleich(suche(t, 'anteil frauen in prozent>50').texte, ['A', 'C'], 'Unterstrich im Namen, getippt mit Leerzeichen')
  gleich(suche(t, 'anteil der frauen in prozent>50').texte, ['B', 'C'], 'fünf Wörter, zwei davon mit Unterstrich verbunden')
}
{
  // Namen mit vielen Wörtern: die Grenze kommt aus den Spaltennamen, höchstens 12
  const zwoelf = 'a1 b2 c3 d4 e5 f6 g7 h8 i9 j10 k11 l12'
  const t = await tabelle([
    { name: 'gemeinde', typ: 'text', werte: ['Wien', 'Graz', 'Linz'] },
    { name: 'Anteil der Frauen in Prozent', typ: 'zahl', werte: [51, 49, 50.5] },
    { name: zwoelf, typ: 'zahl', werte: [1, 2, 3] },
    { name: zwoelf + ' m13', typ: 'zahl', werte: [1, 2, 3] }
  ])
  gleich(suche(t, 'anteil der frauen in prozent>50').texte, ['Wien', 'Linz'], 'Name aus fünf Wörtern ohne Anführung')
  gleich(suche(t, 'anteil der frauen in prozent>50').hinweise, [], 'fünf Wörter: kein Hinweis')
  gleich(suche(t, 'linz anteil der frauen in prozent>50').texte, ['Linz'], 'Wort davor bleibt ein eigener Begriff')
  gleich(suche(t, zwoelf + '>1').texte, ['Graz', 'Linz'], 'zwölf Wörter gehen ohne Anführung')
  gleich(suche(t, `"${zwoelf} m13">2`).texte, ['Linz'], 'dreizehn Wörter in Anführung')
}

// Zahlen anzeigen ----
{
  const ganz = Array.from({ length: 10000 }, (_, i) => i % 97)
  ganz[1] = 12.5; ganz[7] = 19.99
  const z = zufall(3)
  const anteil = Array.from({ length: 5000 }, () => z())
  const einkommen = Array.from({ length: 5000 }, () => 30000 + z.norm() * 8000)
  anteil[0] = 1.234e-5; anteil[1] = 0.0004; anteil[2] = 1 / 3; anteil[3] = 0
  const t = await tabelle([
    { name: 'betrag', typ: 'zahl', werte: ganz },
    { name: 'anteil', typ: 'zahl', werte: [...anteil, ...new Array(5000).fill(0.5)] },
    { name: 'einkommen', typ: 'zahl', werte: [...einkommen, ...new Array(5000).fill(1000)] },
    { name: 'gross', typ: 'zahl', werte: [1e15 + 2, ...new Array(9999).fill(1)] }
  ])
  const [b, a, e, g] = t.d.spalten
  gleich([b.text(0), b.text(1), b.text(7)], ['0,00', '12,50', '19,99'], '12.5 und 19.99 nicht gerundet, Komma untereinander')
  gleich(b.gerundet, false, 'betrag nicht gerundet')
  gleich(suche(t, 'betrag<13').texte.includes('13'), false, 'keine Zelle zeigt 13 für 12.5')
  gleich([a.stellen, a.gerundet], [4, true], 'Anteile: 4 Stellen, gerundet')
  gleich([a.text(0), a.text(1), a.text(2), a.text(3)], ['1,234e-5', '0,0004', '0,3333', '0,0000'], 'Anteile fest 4 Stellen, sehr kleine als Exponent')
  gleich([a.textGenau(0), a.textGenau(2)], ['0,00001234', '0,333333333333333'], 'textGenau voller Wert')
  gleich([e.stellen, e.gerundet], [1, true], 'Einkommen: 1 Stelle')
  wahr(/^\d{2} \d{3},\d$/.test(e.text(0)), 'Einkommen wie 36 014,5: ' + e.text(0))
  wahr(e.textGenau(0).replace(/\s/g, '').replace(',', '.') === String(Number(t.d.spalten[2].werte[0].toPrecision(15))), 'Einkommen textGenau: ' + e.textGenau(0))
  gleich([g.gerundet, g.text(0), g.textGenau(0)], [true, '1,000e+15', '1 000 000 000 000 002'], 'sehr groß: Exponent, textGenau voll')
  // Suche findet, was angezeigt wird
  const zeile = suche(t, a.text(2), 1).zeilen
  wahr(zeile.includes(2), `angezeigter Wert ${a.text(2)} wird gefunden`)
  gleich(suche(t, '0,333333').zeilen.includes(2), false, 'Stellen, die nicht angezeigt werden, findet die freie Suche nicht')
  gleich(suche(t, 'anteil>0,3333').zeilen.includes(2), true, 'Vergleich rechnet mit dem vollen Wert')
  gleich(suche(t, '12,50').texte, ['12,50'], 'angezeigte Nullen werden gefunden')
}
{
  // Achse: unter 1 zwei geltende Ziffern, Exponent unter 1e-3 und ab 1e15 wie bisher
  const werte = [0, 0.0012, 0.0049, 0.001, 0.000999, 0.0123, 0.05, 0.5, 1.234, 12.34, 12345, 1234567, 1e15, -0.0012]
  const t = await tabelle([{ name: 'anteil', typ: 'zahl', werte }, { name: 'jahr', typ: 'zahl', werte }])
  gleich(werte.map(v => t.d.spalten[0].achse(v)), ['0', '0,0012', '0,0049', '0,001', '1,0e-3', '0,012', '0,05', '0,5', '1,23', '12,3', '12 345', '1,2 Mio.', '1,0e+15', '-0,0012'], 'Achse mit Tausendern')
  gleich(werte.map(v => t.d.spalten[1].achse(v)), ['0', '0,0012', '0,0049', '0,001', '1,0e-3', '0,012', '0,05', '0,5', '1,23', '12', '12345', '1234567', '1,0e+15', '-0,0012'], 'Achse ohne Tausender')
}

// Freie Suche in sehr großen Zahlenspalten ----
{
  const z = zufall(5)
  const n = 1.6e6
  const spec = [0, 1, 2, 3].map(i => ({ name: 'x' + (i + 1), typ: 'zahl', werte: Float64Array.from({ length: n }, () => z.norm()), dezimalen: 7 }))
  spec.forEach(s => { s.werte = Array.from(s.werte) })
  spec[3].werte[5] = 12345.678
  const t = await laden(spec)
  gleich(t.d.spalten.map(s => s.freieSuche), [true, true, true, false], 'bis 6 Mio. Werte frei durchsucht')
  const r = suche(t, '12345')
  gleich(r.hinweise, ['Zahlen in Spalte „x4“ sucht die freie Suche nicht durch, die Tabelle ist dafür zu groß. Gezielt geht es mit x4:123 oder x4>5.'], 'Hinweis auf nicht durchsuchte Spalte')
  gleich(suche(t, 'x4:12345').zeilen, [5], 'gezielt geht es')
  gleich(suche(t, 'graz').hinweise, [], 'Wörter: kein Hinweis')
}

// Laden: Binärformat prüfen ----
{
  const { daten: D } = await module()
  const { kopf, puffer } = binaer([{ name: 'x', typ: 'zahl', werte: [1, NaN, null, Infinity, -Infinity, 2.5] }, { name: 't', typ: 'text', werte: ['a', null, 'b', 'a', 'b', 'c'] }, { name: 'l', typ: 'logisch', werte: [true, false, null, true, true, false] }])
  const versuch = async (k, p) => {
    globalThis.fetch = async datei => datei === 'daten.json' ? { ok: true, json: async () => k } : { ok: true, arrayBuffer: async () => p }
    try { return await D.datenLaden() } catch (e) { return e.message }
  }
  const d = await versuch(structuredClone(kopf), puffer.slice(0))
  gleich([0, 1, 2, 3, 4, 5].map(r => d.spalten[0].text(r)), ['1,0', 'NaN', null, 'Inf', '-Inf', '2,5'], 'NA, NaN, Inf aus dem Binärblock')
  gleich([0, 1, 2].map(r => d.spalten[1].text(r)), ['a', null, 'b'], 'Text aus Codes')
  gleich([0, 1, 2].map(r => d.spalten[2].text(r)), ['TRUE', 'FALSE', null], 'ja/nein aus i8')
  wahr(/daten.bin hat/.test(await versuch({ ...structuredClone(kopf), bytes: kopf.bytes + 8 }, puffer.slice(0))), 'falsche Länge wird erkannt')
  const k2 = structuredClone(kopf); k2.spalten[1].puffer.start = kopf.bytes
  wahr(/außerhalb/.test(await versuch(k2, puffer.slice(0))), 'Spalte außerhalb wird erkannt')
  const k3 = structuredClone(kopf); k3.spalten[0].puffer.n = 5
  wahr(/statt 6 Werte/.test(await versuch(k3, puffer.slice(0))), 'falsche Länge der Spalte wird erkannt')
  const p4 = puffer.slice(0); new Int32Array(p4, kopf.spalten[1].puffer.start, 6)[0] = 7
  wahr(/passt zu keinem Wert/.test(await versuch(structuredClone(kopf), p4)), 'Code außerhalb der Stufen wird erkannt')
  const k5 = structuredClone(kopf); k5.spalten[0].nan = [0]
  wahr(/NaN-Liste/.test(await versuch(k5, puffer.slice(0))), 'falsche NaN-Liste wird erkannt')
  const k6 = structuredClone(kopf); k6.spalten[0].puffer.art = 'i32'
  wahr(/falsche Format/.test(await versuch(k6, puffer.slice(0))), 'falsches Format wird erkannt')

  // kiZeilen
  gleich(Array.from(D.kiZeilen({ zeilen: [0, 3, 5], n: 3, n_na: 1 }, 6).zeilen), [0, 3, 5], 'kiZeilen gültig')
  gleich(D.kiZeilen({ zeilen: [], n: 0, n_na: 0 }, 6).nNA, 0, 'kiZeilen leer')
  const wirft = f => { try { f(); return '' } catch (e) { return e.message } }
  wahr(/Zeile 7 gibt es nicht/.test(wirft(() => D.kiZeilen({ zeilen: [0, 6], n: 2, n_na: 0 }, 6))), 'kiZeilen außerhalb')
  wahr(/doppelt/.test(wirft(() => D.kiZeilen({ zeilen: [3, 3], n: 2, n_na: 0 }, 6))), 'kiZeilen doppelt')
  wahr(/gemeldet/.test(wirft(() => D.kiZeilen({ zeilen: [1], n: 2, n_na: 0 }, 6))), 'kiZeilen Anzahl')
  wahr(/NA/.test(wirft(() => D.kiZeilen({ zeilen: [1], n: 1, n_na: 6 }, 6))), 'kiZeilen NA zu viele')

  // spanne und Verteilung ohne Werte
  gleich(D.spanne(d.spalten[0]), 1.5, 'spanne ohne Inf')
  gleich(D.spanne(d.spalten[1]), -Infinity, 'spanne Text')
  const leer = await laden([{ name: 'leer', typ: 'zahl', werte: [null, null] }, { name: 'tag', typ: 'datum', werte: [null, null] }])
  const v = D.verteilungAlle(leer.d.spalten[0])
  gleich([v.min, v.max, v.endlich, v.na, v.tage], [null, null, 0, 2, null], 'nur NA: keine Achse 0 … 0')
  gleich(D.verteilungAlle(leer.d.spalten[1]).min, null, 'Datum nur NA: kein 1970-01-01')
  gleich(D.spanne(leer.d.spalten[0]), -Infinity, 'spanne nur NA')
  gleich([leer.d.spalten[0].achse(null), leer.d.spalten[1].achse(null)], ['', ''], 'Achse ohne Werte bleibt leer')
  const kat = D.verteilungAlle(d.spalten[1])
  gleich([kat.verschieden, kat.gueltig, kat.haeufigster, kat.anteil(0), kat.naAnteil, kat.alleVerschieden, kat.etwaGleich], [3, 5, 0, 0.4, 1 / 6, false, true], 'Kategorie-Felder')
  const lg = D.verteilungAlle(d.spalten[2])
  gleich([lg.ja, lg.jaAnteil, lg.naAnteil], [3, 0.5, 1 / 6], 'ja/nein-Felder')
}

// Sortieren: gleiche Reihenfolge wie der alte Vergleich, auch mit NA, -0, Inf, Gleichständen und Teilmengen ----
{
  const z = zufall(11)
  const n = 20000
  const spec = [
    { name: 'zahl', typ: 'zahl', werte: Array.from({ length: n }, () => { const u = z(); return u < 0.05 ? null : u < 0.06 ? NaN : u < 0.07 ? -0 : u < 0.08 ? Infinity : u < 0.09 ? -Infinity : Math.round(z.norm() * 100) / 10 }) },
    { name: 'text', typ: 'text', werte: Array.from({ length: n }, () => z() < 0.05 ? null : z.wahl(['Graz', 'graz', 'Wien', 'Ärzte', 'Arzt', 'b10', 'b9', 'Zell am See', ''])) },
    { name: 'tag', typ: 'datum', werte: Array.from({ length: n }, () => z() < 0.05 ? null : 19000 + z.int(0, 50)) },
    { name: 'ok', typ: 'logisch', werte: Array.from({ length: n }, () => z() < 0.1 ? null : z() < 0.5) },
    { name: 'fak', typ: 'faktor', werte: Array.from({ length: n }, () => z.wahl(['hoch', 'mittel', 'tief', null])), stufen: ['tief', 'mittel', 'hoch'] }
  ]
  const t = await laden(spec)
  const sammler = new Intl.Collator('de', { numeric: true, sensitivity: 'base' })
  const k = s => {
    if (s.typ === 'text') return r => s.codes[r] < 0 ? NaN : s.stufen[s.codes[r]]
    if (s.typ === 'faktor') return r => s.codes[r] < 0 ? NaN : s.codes[r]
    if (s.typ === 'logisch') return r => s.werte[r] < 0 ? NaN : s.werte[r]
    return r => s.werte[r]
  }
  const referenz = (zeilen, sortierung) => Array.from(zeilen).sort((a, b) => {
    for (const { spalte, richtung } of sortierung) {
      const s = t.d.spalten[spalte]
      const x = k(s)(a); const y = k(s)(b)
      const xn = typeof x === 'number' && Number.isNaN(x); const yn = typeof y === 'number' && Number.isNaN(y)
      if (xn || yn) { if (xn && yn) continue; return xn ? 1 : -1 }
      const c = typeof x === 'string' ? sammler.compare(x, y) : (x < y ? -1 : x > y ? 1 : 0)
      if (c) return richtung === 'ab' ? -c : c
    }
    return a - b
  })
  const alle = alleZeilen(n)
  const teil = alle.filter(r => r % 3 === 0)
  for (const s of t.d.spalten) {
    for (const richtung of ['auf', 'ab']) {
      const so = [{ spalte: s.index, richtung }]
      gleich(Array.from(t.daten.sortieren(t.d.spalten, alle, so)).join(), referenz(alle, so).join(), `sortieren ${s.name} ${richtung}`)
      gleich(Array.from(t.daten.sortieren(t.d.spalten, teil, so)).join(), referenz(teil, so).join(), `sortieren ${s.name} ${richtung} Teilmenge`)
    }
  }
  const zwei = [{ spalte: 1, richtung: 'auf' }, { spalte: 0, richtung: 'ab' }]
  gleich(Array.from(t.daten.sortieren(t.d.spalten, teil, zwei)).join(), referenz(teil, zwei).join(), 'zwei Spalten')
  // nachPunkten wie der alte Vergleich
  const p = Float32Array.from({ length: teil.length }, () => z.wahl([100, 115, 125, 165, 40, 30, 61]))
  const alt = Array.from(teil.keys()).sort((a, b) => (p[b] - p[a]) || (teil[a] - teil[b])).map(i => teil[i])
  gleich(Array.from(t.daten.nachPunkten(teil, p)).join(), alt.join(), 'nachPunkten')
  const durcheinander = Int32Array.from([5, 3, 9, 1])
  gleich(Array.from(t.daten.nachPunkten(durcheinander, Float32Array.from([1, 2, 1, 2]))), [1, 3, 5, 9], 'nachPunkten unsortierte Eingabe')
}

// Sortieren einer Textspalte: sofort und nach dem Hintergrund dieselbe Reihenfolge wie der Sammler ----
{
  const z = zufall(13)
  const teile = ['Hauptstraße', 'St. Pölten-Straße', 'Ärztegasse', 'am Bach', 'Zur Linde', 'Ölmühle', 'ID-0042', 'id-42', '']
  const werte = Array.from({ length: 20000 }, (_, i) => `${z.wahl(teile)} ${z.int(1, 300)}/${z.int(0, 50)}`)
  const sammler = new Intl.Collator('de', { numeric: true, sensitivity: 'base' })
  const pruefen = (t, name) => {
    const r = t.daten.sortieren(t.d.spalten, alleZeilen(werte.length), [{ spalte: 0, richtung: 'auf' }])
    let falsch = 0
    for (let i = 1; i < r.length; i++) {
      const c = sammler.compare(werte[r[i - 1]], werte[r[i]])
      if (c > 0 || (c === 0 && r[i - 1] > r[i])) falsch++
    }
    gleich(falsch, 0, name)
  }
  pruefen(await laden([{ name: 'adresse', typ: 'text', werte }]), 'Rang sofort wie der Sammler')
  const t = await laden([{ name: 'adresse', typ: 'text', werte }])
  globalThis.requestIdleCallback = f => setTimeout(() => f({ timeRemaining: () => 2 }), 0)
  await t.daten.suchindexImHintergrund(t.d.spalten)
  delete globalThis.requestIdleCallback
  pruefen(t, 'Rang aus dem Hintergrund wie der Sammler')
}

// Inf in Datum und Zeit: Zelle „Inf“, die Suche wirft nicht und findet sie wie in einer Zahlspalte ----
{
  const t = await tabelle([
    { name: 'z', typ: 'zeit', werte: [0, Infinity, 1705314600, -Infinity], tz: 'Europe/Vienna' },
    { name: 'd', typ: 'datum', werte: [1, Infinity, -Infinity, 19737] },
    { name: 'x', typ: 'zahl', werte: [1, Infinity, 2, -Infinity] }
  ])
  gleich([0, 1, 2, 3].map(i => t.d.spalten[0].text(i)), ['1970-01-01 01:00:00', 'Inf', '2024-01-15 11:30:00', '-Inf'], 'Zeit mit Inf: Zellen')
  let geworfen = null
  try { suche(t, '1970') } catch (e) { geworfen = e.message }
  gleich(geworfen, null, 'freie Suche in Zeitspalte mit Inf wirft nicht')
  gleich(suche(t, '1970').zeilen, [0], 'freie Suche 1970 mit Inf in der Spalte')
  gleich(suche(t, 'z:inf').zeilen, suche(t, 'x:inf').zeilen, 'z:inf wie in der Zahlspalte')
  gleich(suche(t, 'z:-inf').zeilen, suche(t, 'x:-inf').zeilen, 'z:-inf wie in der Zahlspalte')
  gleich(suche(t, 'd:inf').zeilen, [1, 2], 'd:inf findet Inf und -Inf')
  gleich(suche(t, 'd:-inf').zeilen, [2], 'd:-inf findet nur -Inf')
  // Vergleiche mit Inf wie in R (which(x < Inf) usw.)
  gleich(suche(t, 'z<inf').zeilen, [0, 2, 3], 'z < Inf wie R')
  gleich(suche(t, 'z=inf').zeilen, [1], 'z = Inf wie R')
  gleich(suche(t, 'z!=-inf').zeilen, [0, 1, 2], 'z != -Inf wie R')
  gleich(suche(t, 'd=-inf').zeilen, [2], 'd = -Inf wie R')
  gleich(suche(t, 'd>=inf').zeilen, [1], 'd >= Inf wie R')
  gleich(suche(t, 'd>-inf').zeilen, [0, 1, 3], 'd > -Inf wie R')
  gleich(suche(t, 'z<inf').a.begriffe[0].beschreibung, 'z < Inf', 'Beschreibung z < Inf')
  gleich(suche(t, 'd=-inf').hinweise, [], 'd = -Inf ohne Hinweis')
}

// Obergrenze: liegt der Tag in UTC jenseits, steht die Zahl da, auch westlich von UTC (R zeigt dort NA) ----
{
  const ersterTag = j => { const k = Math.floor((j - 2000) / 400); return Date.UTC(j - 400 * k, 0, 1) / 864e5 + k * 146097 }
  const grenze = ersterTag(2147483648) * 86400
  gleich(grenze, 67767976233532800, 'erste Sekunde nach dem Jahr 2147483647 in UTC')
  // über 2^53 liegen die Sekunden 8 auseinander
  const w = [grenze - 8, grenze, grenze + 3600]
  gleich(await zeigen(w, 'America/Bogota'), ['2147483647-12-31 18:59:52', String(grenze), String(grenze + 3600)], 'Obergrenze Bogotá')
  gleich(await zeigen(w, 'Etc/GMT+12'), ['2147483647-12-31 11:59:52', String(grenze), String(grenze + 3600)], 'Obergrenze UTC-12')
  gleich(await zeigen(w, 'Asia/Tokyo'), [String(grenze - 8), String(grenze), String(grenze + 3600)], 'Obergrenze Tokio: Ortszeit schon darüber')
  // Unten zeigt R östlich von UTC das Datum, auch wenn der Tag in UTC noch davor liegt
  const u = -67768040578122000
  gleich(await zeigen([u], 'Europe/Vienna'), ['-2147481747-01-01 00:05:21'], 'Untergrenze Wien wie R')
  gleich(await zeigen([u], 'Asia/Tokyo'), ['-2147481747-01-01 08:18:59'], 'Untergrenze Tokio wie R')
  gleich(await zeigen([u], 'America/Bogota'), [String(u)], 'Untergrenze Bogotá: R zeigt NA, hier die Zahl')
}

// Achse: Jahre per Muster, auch mit weniger oder mehr als vier Ziffern ----
{
  const { achsenTexte } = await import(new URL('../../inst/dav_tabelle/tabelle.js', import.meta.url).href)
  const { daten } = await module()
  const ersterTag = j => { const k = Math.floor((j - 2000) / 400); return Date.UTC(j - 400 * k, 0, 1) / 864e5 + k * 146097 }
  const achse = async spec => {
    const s = (await tabelle([spec])).d.spalten[0]
    return achsenTexte(s, daten.verteilungAlle(s))
  }
  gleich(await achse({ name: 'd', typ: 'datum', werte: [ersterTag(-1234) + 40, ersterTag(318857) + 40] }), [['-1234', '318857']], 'Datum: Jahre -1234 bis 318857')
  gleich(await achse({ name: 'd', typ: 'datum', werte: [ersterTag(12345), ersterTag(12345) + 3] }), [['12345-01-01', '12345-01-04'], ['12345', '12345']], 'Datum: Tage im Jahr 12345')
  const mittag = ersterTag(12345) * 86400 + 12 * 3600
  gleich(await achse({ name: 'z', typ: 'zeit', werte: [mittag, mittag + 5400], tz: 'UTC' }), [['12:00', '13:30']], 'Zeit: Minuten im Jahr 12345')
  gleich(await achse({ name: 'z', typ: 'zeit', werte: [mittag, mittag + 3 * 86400], tz: 'UTC' }), [['12345-01-01', '12345-01-04'], ['12345', '12345']], 'Zeit: Tage im Jahr 12345')
  gleich(await achse({ name: 'z', typ: 'zeit', werte: [mittag, mittag + 40], tz: 'UTC' }), [['12:00:00', '12:00:40']], 'Zeit: Sekunden im Jahr 12345')
  gleich(await achse({ name: 'z', typ: 'zeit', werte: [ersterTag(-1234) * 86400, ersterTag(10000) * 86400], tz: 'UTC' }), [['-1234', '10000']], 'Zeit: Jahre -1234 bis 10000')
}

console.log(`${gut} gut, ${fehler.length} falsch (TZ=${process.env.TZ ?? 'lokal'})`)
for (const f of fehler) console.log('FALSCH: ' + f)
process.exitCode = fehler.length ? 1 : 0
