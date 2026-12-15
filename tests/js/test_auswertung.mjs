// Prüft das Ergebnis einer KI-Auswertung im Browser-Code: node tests/js/test_auswertung.mjs
import { module } from './lib.mjs'

let gut = 0
const fehler = []
function gleich (ist, soll, name) {
  const a = JSON.stringify(ist)
  const b = JSON.stringify(soll)
  if (a === b) gut++
  else fehler.push(`${name}\n   ist:  ${a}\n   soll: ${b}`)
}
function wirft (f, muster, name) {
  try { f(); fehler.push(`${name}: wirft nicht`) } catch (e) { gleich(muster.test(e.message), true, `${name}: ${e.message}`) }
}

const { daten: { auswertungLesen, auswertungWert, auswertungTsv } } = await module()

// So kommt es aus dav_tabelle_ki_filtern() in R/dav_tabelle_ki.R
const roh = {
  gruppen: [{ name: 'land', expr: 'bundesland' }],
  werte: [{ name: 'anzahl', expr: 'n()' }, { name: 'anteil', expr: 'round(mean(x > 1) * 100, 1)' }],
  sortieren: '-anzahl',
  hoechstens: 2,
  spalten: [
    { name: 'land', typ: 'text', gruppe: true, werte: ['Wien', null] },
    { name: 'anzahl', typ: 'zahl', gruppe: false, werte: [12345, 7] },
    { name: 'anteil', typ: 'zahl', gruppe: false, werte: [0.012345, '-Inf'] }
  ],
  n_gruppen: 9,
  n_ergebnis: 2
}

// Lesen ----
{
  const a = auswertungLesen(roh)
  gleich(a.zeilen, 2, 'Zeilen aus der Länge der Spalten')
  gleich([a.nGruppen, a.nErgebnis], [9, 2], 'Gruppen gesamt und gezeigt')
  gleich(a.spec, { gruppen: roh.gruppen, werte: roh.werte, sortieren: '-anzahl', hoechstens: 2 }, 'spec geht unverändert zurück an R')
  gleich(a.spalten.map(s => s.gruppe), [true, false, false], 'Gruppenspalten erkannt')
  const ohne = auswertungLesen({ ...roh, n_gruppen: undefined, n_ergebnis: -1 })
  gleich([ohne.nGruppen, ohne.nErgebnis], [2, 2], 'fehlende Zahlen: so viele wie Zeilen')
  wirft(() => auswertungLesen(null), /keine Spalten/, 'ohne Auswertung')
  wirft(() => auswertungLesen({ spalten: [] }), /keine Spalten/, 'ohne Spalten')
  wirft(() => auswertungLesen({ spalten: [{ name: 'a', werte: [1, 2] }, { name: 'b', werte: [1] }] }), /ungleich lang/, 'ungleich lange Spalten')
  wirft(() => auswertungLesen({ spalten: [{ name: 'a', werte: 'x' }] }), /ungleich lang/, 'werte ist kein Array')
}

// Anzeigen ----
{
  gleich(auswertungWert(12345, 'zahl'), new Intl.NumberFormat('de-AT').format(12345), 'Tausendertrennung wie in der Tabelle (de-AT)')
  gleich(auswertungWert(12345, 'zahl').length, 6, 'mit Trennzeichen')
  gleich(auswertungWert(12345, 'zahl', true), '12345', 'Gruppe ohne Tausenderpunkt')
  gleich(auswertungWert(2024, 'zahl', true), '2024', 'Jahr als Gruppe')
  gleich(auswertungWert(3.14159, 'zahl'), '3,14', 'zwei Nachkommastellen')
  gleich(auswertungWert(0.012345, 'zahl'), '0,0123', 'unter 1: drei gültige Stellen')
  gleich(auswertungWert(0, 'zahl'), '0', 'null')
  gleich(auswertungWert(-1.5, 'zahl'), '-1,5', 'negativ')
  gleich(auswertungWert(null, 'zahl'), 'NA', 'NA')
  gleich(auswertungWert('-Inf', 'zahl'), '-Inf', 'Inf als Text bleibt Text')
  gleich(auswertungWert('Wien', 'text'), 'Wien', 'Text')
  gleich(auswertungWert('TRUE', 'logisch'), 'TRUE', 'logisch')
}

// Kopieren ----
{
  const a = auswertungLesen(roh)
  gleich(auswertungTsv(a), 'land\tanzahl\tanteil\nWien\t12345\t0,012345\n\t7\t-Inf', 'TSV: ungerundet, Dezimalkomma, NA leer')
  const schwierig = auswertungLesen({ spalten: [{ name: 'a\tb', typ: 'text', werte: ['x"y', 'z\nw'] }] })
  gleich(auswertungTsv(schwierig), '"a\tb"\n"x""y"\n"z\nw"', 'TSV: Tabulator, Anführungszeichen und Umbruch in Anführungszeichen')
}

console.log(`${gut} gut, ${fehler.length} falsch`)
for (const f of fehler) console.log('FALSCH: ' + f)
process.exitCode = fehler.length ? 1 : 0
