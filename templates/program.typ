// Program liturgic — șablon PDF (design „Foișorul Mavrocordaților”).
//
// Datele sunt scrise de rută în „data.json”, în directorul de compilare.
// Structura: { "<zi>": { "data": "<text>", "activitati": [{ "nume", "ora" }] } }
//
// Fonturi (bundle în „fonts/”, OFL): Cinzel (titlu), Cormorant SC (rest).
// Compilare: typst compile --font-path fonts program.typ program.pdf

// ─── Paletă ──────────────────────────────────────────────────────────────
#let gold = rgb("#d4ac20") // fundal de rezervă, dacă lipsește textura
#let ink = rgb("#3b2a12") // maro espresso pentru text

// ─── Date ────────────────────────────────────────────────────────────────
#let program = json("data.json")
#let zile = program.pairs()

// Titlu-case sigur pe UTF-8 (diacritice): prima grupă grafemică → majusculă.
#let title-case(s) = {
  let cl = s.clusters()
  if cl.len() == 0 { return s }
  upper(cl.first()) + cl.slice(1).join()
}

// Oră normalizată la HH:MM („8:00” → „08:00”, „8:5” → „08:05”, gol → gol).
#let fmt-time(t) = {
  if t == none or t == "" { return "" }
  let p = t.split(":")
  let h = p.at(0)
  if h.len() == 1 { h = "0" + h }
  let m = p.at(1, default: "00")
  if m.len() == 1 { m = "0" + m }
  h + ":" + m
}

// Dată ISO („2026-01-24”) → părțile (an, lună, zi), sau none dacă nu e ISO.
#let iso-parts(s) = {
  if type(s) != str { return none }
  let p = s.split("-")
  if p.len() == 3 and p.at(0).len() == 4 and p.at(1).len() == 2 and p.at(2).len() == 2 {
    p
  } else { none }
}

// Data unei zile: „2026-01-24” → „24.01”; dacă nu e ISO, textul brut.
#let fmt-date(s) = {
  let p = iso-parts(s)
  if p == none { return s }
  p.at(2) + "." + p.at(1)
}

// Interval săptămânal pentru subtitlu: „Săptămâna 23.08 – 30.08.2026”.
// La trecerea dintr-un an în altul se arată ambii ani: „29.12.2026 – 04.01.2027”.
// Dacă datele nu sunt ISO, se arată textul brut (compatibilitate).
#let subtitle = {
  if zile.len() == 0 {
    "Săptămâna"
  } else {
    let a = iso-parts(zile.first().at(1).data)
    let b = iso-parts(zile.last().at(1).data)
    if a == none or b == none {
      "Săptămâna " + zile.first().at(1).data + " – " + zile.last().at(1).data
    } else if a.at(0) == b.at(0) {
      // același an → an doar la final
      "Săptămâna " + a.at(2) + "." + a.at(1) + " – " + b.at(2) + "." + b.at(1) + "." + b.at(0)
    } else {
      // an diferit → ambii ani
      "Săptămâna " + a.at(2) + "." + a.at(1) + "." + a.at(0) + " – " + b.at(2) + "." + b.at(1) + "." + b.at(0)
    }
  }
}

// ─── Pagină ──────────────────────────────────────────────────────────────
#set page(
  width: 148mm,
  height: 210mm,
  // margin: (x: 16mm, top: 130mm, bottom: 18mm),
  margin: 0mm,
  fill: gold,
  background: {
    // Textura aurie pe toată pagina.
    place(top + left, image(
      "fundal.jpg",
      width: 100%,
      height: 100%,
      fit: "cover",
    ))
    // Stema estompată, filigran central.
    place(
      center + horizon,
      dy: 3.1mm,
      image(
        "logo-fundal.png",
        width: 98mm,
        height: 147mm,
      ),
    )
    // Chenar ornamental pe marginea dreapta.
    place(
      center + horizon,
      dx: 50% - 8.5pt,
      dy: 9.6mm,
      rotate(
        -90deg,
        scale(
          y: -100%,
          image(
            "margine.png",
          ),
        ),
      ),
    )
    // Chenar ornamental pe marginea stanga.
    place(
      center + horizon,
      dx: -50% + 8.5pt,
      dy: 9.6mm,
      rotate(
        -90deg,
        image(
          "margine.png",
        ),
      ),
    )
    // Header logo
    place(top + center, [
      #image("logo-header.png", height: 11mm)
    ])
    // Header title
    place(top + center, dy: 13mm, [
      #text(font: "Cinzel", size: 26pt)[Program]
    ])
    // Header subtitle
    place(top + center, dy: 23mm, [
      #text(font: "Cormorant SC", size: 20pt)[#subtitle]
    ])
    // Footer
    place(bottom + center, dx: -15mm, dy: -5.2mm, image("linie-footer.png"))
    place(bottom + center, dx: 15mm, dy: -5.2mm, image("linie-footer.png"))
    place(bottom + center, dy: -4.2mm, [
      #set par(leading: 0.5em)
      #linebreak()
      #text(font: "Cormorant SC", size: 6.9pt)[BISERICA]
      #linebreak()
      #text(
        font: "Cormorant SC",
        size: 8.9pt,
      )[FOIȘORUL]
      #linebreak()
      #text(
        font: "Cormorant SC",
        size: 8.9pt,
      )[MAVROCORDAȚILOR]
    ])
  },
)

#set text(fill: ink, lang: "ro")
#set par(leading: 0.5em, spacing: 0.5em)

// ─── Un bloc pentru fiecare zi ───────────────────────────────────────────
#let day-block(name, date, acts, ag: 6.9pt, tight: 0.3) = {
  grid(
    columns: (auto, 1fr),
    column-gutter: 12pt,
    // Coloana stângă: numele zilei + data (interlinie strânsă).
    {
      set par(leading: 0.35em)
      text(
        font: "Cormorant SC",
        weight: "bold",
        size: 14pt,
        tracking: 0.5pt,
      )[#name]
      linebreak()
      text(font: "Cormorant SC", size: 11pt)[#fmt-date(date)]
    },
    // Coloana dreaptă: activitățile, aliniate la dreapta, cu ora în capăt.
    {
      set par(leading: 0.4em)
      grid(
        columns: (1fr, auto),
        column-gutter: 10pt,
        row-gutter: 0pt,
        // Activitatile fara ora „urmeaza” pe cea de deasupra → spatiu mai mic.
        inset: (x, y) => (
          top: if y == 0 { 0pt } else if acts.at(y).ora == "" {
            ag * tight
          } else { ag },
        ),
        ..acts
          .map(a => (
            align(right, text(
              font: "Cormorant SC",
              weight: "bold",
              size: 10.5pt,
            )[#a.nume]),
            align(right, text(
              font: "Cormorant SC",
              weight: "bold",
              size: 10.5pt,
            )[#fmt-time(a.ora)]),
          ))
          .flatten(),
      )
    },
  )
  image("despartitor.png", width: 100%)
}

#set page(
  margin: (x: 13mm, top: 42mm, bottom: 19mm),
)

#let program_fit(program) = {
  let GUTTER-MIN = 3mm // spațiul minim între zile
  let GUTTER-MAX = 22mm // plafon pt. spațiul între zile
  let AG = 6.9pt // spațiu confortabil între activități distincte
  let AG-MIN = 0pt

  block(
    // fill: teal,
    width: 100%,
    height: 100%,
    layout(size => {
      let pairs = program.pairs()
      let n = pairs.len()
      let gaps = calc.max(n - 1, 1)
      let day-heights(ag) = pairs.map(((zi, info)) => {
        measure(block(
          width: size.width,
          day-block(title-case(zi), info.data, info.activitati, ag: ag),
        )).height
      })

      // 1) Micșorează spațiul dintre activități DOAR dacă nu încape altfel.
      let ag = AG
      if day-heights(AG).sum(default: 0pt) + GUTTER-MIN * gaps > size.height {
        let lo = AG-MIN
        let hi = AG
        for _ in range(24) {
          let mid = (lo + hi) / 2
          if (
            day-heights(mid).sum(default: 0pt) + GUTTER-MIN * gaps
              <= size.height
          ) {
            lo = mid
          } else { hi = mid }
        }
        ag = lo
      }

      // 2) Umple pagina prin SPAȚIUL DINTRE ZILE; linia despărțitoare rămâne lipită de zi.
      let total = day-heights(ag).sum(default: 0pt)
      let g = calc.max(GUTTER-MIN, calc.min(
        GUTTER-MAX,
        (size.height - total) / gaps,
      ))
      let blocks = pairs.map(((zi, info)) => block(
        // fill: white,
        width: size.width,
        day-block(title-case(zi), info.data, info.activitati, ag: ag),
      ))
      let body = grid(rows: (auto,) * n, row-gutter: g, ..blocks)

      // siguranță: dacă nici cu spații minime nu încape, scalează (nu trece pe pagina 2)
      let used = total + g * gaps
      if used > size.height {
        let s = size.height / used
        scale(
          origin: top + center,
          x: s * 100%,
          y: s * 100%,
          reflow: true,
          body,
        )
      } else { body }
    }),
  )
}

#program_fit(program)
