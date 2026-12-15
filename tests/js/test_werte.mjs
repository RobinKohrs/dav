// Prüft den Wertefilter im Browser-Code: node tests/js/test_werte.mjs
import { laden, alleZeilen } from './lib.mjs'

let gut = 0
const fehler = []
function gleich (ist, soll, name) {
  const a = JSON.stringify(ist)
  const b = JSON.stringify(soll)
  if (a === b) gut++
  else fehler.push(`${name}\n   ist:  ${a}\n   soll: ${b}`)
}

const t = await laden([
  { name: 'ort', typ: 'text', werte: ['Wien', 'Graz', 'Wien', null, 'Linz', 'Wien', 'Graz', null] },
  { name: 'art', typ: 'faktor', stufen: ['klein', 'mittel', 'groß'], werte: ['klein', 'groß', 'groß', 'klein', null, 'mittel', 'klein', 'groß'] },
  { name: 'x', typ: 'zahl', werte: [1, 2, 3, 4, 5, 6, 7, 8] }
])
const { werteFiltern, wertGewaehlt, werteSetzen, alleCodes, codesOrdnen, werteFuerR } = t.daten
const [ort, art] = t.d.spalten
const alle = alleZeilen(t.d.n)
// Codes nach Wert: Wien 0, Graz 1, Linz 2, NA -1
const code = (s, wert) => wert === null ? -1 : s.stufen.indexOf(wert)
const filter = (ohne, ...werte) => ({ ohne, codes: new Set(werte.map(w => code(ort, w))) })
const zeilen = werte => Array.from(werteFiltern(t.d.spalten, alle, werte))

// Filtern ----
{
  gleich(werteFiltern(t.d.spalten, alle, new Map()), alle, 'Ohne Filter dieselben Zeilen, kein neues Array')
  gleich(zeilen(new Map([[0, filter(false, 'Wien')]])), [0, 2, 5], 'nur Wien')
  gleich(zeilen(new Map([[0, filter(false, 'Wien', null)]])), [0, 2, 3, 5, 7], 'nur Wien und NA')
  gleich(zeilen(new Map([[0, filter(true, 'Wien')]])), [1, 3, 4, 6, 7], 'ohne Wien behält NA')
  gleich(zeilen(new Map([[0, filter(true, 'Wien', null)]])), [1, 4, 6], 'ohne Wien und NA')
  gleich(zeilen(new Map([[0, filter(false)]])), [], 'keine Werte: keine Zeilen')
  const beide = new Map([[0, filter(true, null)], [1, { ohne: false, codes: new Set([code(art, 'groß')]) }]])
  gleich(zeilen(beide), [1, 2], 'zwei Spalten: UND, Faktor über Stufen')
  gleich(Array.from(werteFiltern(t.d.spalten, Int32Array.from([5, 0, 2]), new Map([[0, filter(false, 'Wien')]]))), [5, 0, 2], 'Reihenfolge der Zeilen bleibt')
}

// Haken ----
{
  gleich([wertGewaehlt(null, 0), wertGewaehlt(null, -1)], [true, true], 'ohne Filter alles gewählt')
  gleich([0, 1, 2, -1].map(c => wertGewaehlt(filter(true, 'Wien'), c)), [false, true, true, true], 'ohne Wien')
  gleich([0, 1, 2, -1].map(c => wertGewaehlt(filter(false, 'Wien', null), c)), [true, false, false, true], 'nur Wien und NA')
}

// Setzen: die kürzere Liste wird gespeichert ----
{
  const a = alleCodes(ort)
  gleich(a, [0, 1, 2, -1], 'alle Codes mit NA, weil NA vorkommt')
  gleich(alleCodes(t.d.spalten[1]), [0, 1, 2, -1], 'Faktor mit NA')
  const lesbar = f => f && { ohne: f.ohne, codes: [...f.codes].sort() }

  let f = werteSetzen(null, [0], false, a)
  gleich(lesbar(f), { ohne: true, codes: [0] }, 'Wien abhaken: ohne Wien')
  f = werteSetzen(f, [1], false, a)
  gleich(lesbar(f), { ohne: true, codes: [0, 1] }, 'Graz dazu: ohne zwei von vier')
  f = werteSetzen(f, [2], false, a)
  gleich(lesbar(f), { ohne: false, codes: [-1] }, 'drei von vier weg: kippt zu nur NA')
  f = werteSetzen(f, [0, 1, 2], true, a)
  gleich(f, null, 'alles wieder angehakt: kein Filter')
  gleich(lesbar(werteSetzen(null, [2], true, a)), null, 'Haken setzen, der schon da ist: kein Filter')
  gleich(lesbar(werteSetzen({ ohne: false, codes: new Set() }, [1], true, a)), { ohne: false, codes: [1] }, 'aus keinem Wert: nur Graz')
  gleich(lesbar(werteSetzen({ ohne: false, codes: new Set([1]) }, [1], false, a)), { ohne: false, codes: [] }, 'letzten Haken weg: keine Werte, nicht null')
}

// Ordnen und an R ----
{
  gleich(codesOrdnen(ort, [-1, 2, 1, 0]), [0, 1, 2, -1], 'häufigste zuerst, NA am Ende')
  gleich(codesOrdnen(art, [0, 1, 2, -1]), [0, 2, 1, -1], 'gleich häufig: kleinerer Code zuerst')
  const r = werteFuerR(t.d.spalten, new Map([[0, filter(true, 'Linz', null, 'Wien')], [1, { ohne: false, codes: new Set([2, 0]) }]]))
  gleich(r, [
    { spalte: 'ort', ohne: true, werte: ['Wien', 'Linz'], na: true },
    { spalte: 'art', ohne: false, werte: ['klein', 'groß'], na: false }
  ], 'Name, Werte als Text in Code-Reihenfolge, NA getrennt')
  gleich(werteFuerR(t.d.spalten, new Map()), [], 'kein Filter: leere Liste')
}

console.log(`${gut} gut, ${fehler.length} falsch`)
for (const f of fehler) console.log('FALSCH: ' + f)
process.exitCode = fehler.length ? 1 : 0
