<p align="center"><img src="logo.svg" width="200" alt="Brancaleone: uno scudo ammaccato che porta una branca di leone, la zampa con gli artigli, su un pavimento a scacchi, e accanto una lancia storta col suo pennone, a puntini"></p>

# 🏰 brancaleone

> *"Io son Brancaleone da Norcia — e codesto codice... me fa schifo."*

Masnada multi-agente per giudicare le pergamene del codice, levata in nome
et somiglianza della compagnia errante di Mario Monicelli. Goliardica nello
spirito, seria nella fattura.

## Della masnada (architettura)

```
Brancaleone (duce et orchestratore)
├── Teofilatto dei Leonzi   → sicurezza    (vede tradimenti ovunque)
├── Abate Zenone            → dipendenze   (ogni import è un'eresia)
├── Pecoro                  → testing      (traumatizzato dai bachi)
└── Matelda                 → stile        (disprezzo aristocratico per lo mediocre)
```

Ogni cavaliere est **agente parametrico**: medesimo runtime, `.md` diverso.
Lo runtime legge li `.md` come system prompt et li porge a `claude -p`, lo Claude Code sanza interfaccia.
A ciascuno son anco appesi lo `GLOSSARIO.md` et l'`ARALDICA.md`, ché niuno inventi arcaismi de
suo capo — *poche fotte!*

## Della pianta del feudo (struttura del repo)

```
brancaleone/
├── README.md
├── GLOSSARIO.md             # lo lessico, unico libro
├── ARALDICA.md              # lo lignaggio delle lingue
├── orchestrator/
│   └── brancaleone.md       # duce della masnada
├── agents/
│   ├── teofilatto.md        # sicurezza
│   ├── zenone.md            # dipendenze
│   ├── pecoro.md            # testing
│   └── matelda.md           # stile
├── lisp/
│   └── brancaleone.el       # motore parametrico, in Emacs Lisp
├── bin/
│   └── brancaleone          # lo comando: Emacs in batch su quel file
├── verbs/
│   ├── verbs.el             # lo verbo review, per Concione
│   └── review-diff          # lo diff d'un commit, giudicato dalla masnada
├── test/
│   ├── brancaleone-test.el  # la masnada sanza claude
│   ├── verbs-test.el        # lo verbo sanza claude et sanza git
│   └── review-diff-test.sh  # lo diff, sanza claude
├── .claude-plugin/
│   └── plugin.json          # lo repo come plugin di Claude Code
├── commands/
│   └── brancaleone-review.md  # /brancaleone-review, con la cernita
├── tools/
│   └── logo.el              # lo stemma, disegnato a puntini
├── logo.svg
└── flake.nix
```

## Apparecchio (setup)

Lo runtime non parla con niuna API di suo: chiama **`claude -p`**, lo Claude Code
sanza interfaccia, una volta per cavaliere et una per lo duce. Serve dunque
`claude` nello PATH, già autenticato; niuna chiave da esportare, niuna dipendenza
oltre a Emacs, ché lo motore est Emacs Lisp lanciato in batch.

```bash
nix run github:avit-io/brancaleone -- path/to/main.go
```

Per averlo sempre allo fianco, `nix profile install github:avit-io/brancaleone`; o da
altro flake, per overlay:

```nix
inputs.brancaleone.url = "github:avit-io/brancaleone";
# nixpkgs.overlays = [ brancaleone.overlays.default ];   poi: pkgs.brancaleone
```

Sanza Nix: `bin/brancaleone path/to/main.go`, con Emacs 30.1 o più nello PATH.

## Costumanza d'uso

```bash
# Giudica una pergamena (editto medievale colorato in terminale — costumanza)
brancaleone path/to/main.go

# Più pergamene insieme: lo codice et li suoi test, ché Pecoro non pianga a vuoto
brancaleone lisp/sum.el test/sum-test.el

# Giudica un diff et verga lo verdetto in markdown per commento di PR
git diff main | brancaleone --format markdown --output verdetto.md

# Frutto JSON per pipeline
brancaleone main.go --format json --quiet

# Altro modello (li nomi son quelli di claude: opus, sonnet, haiku…)
brancaleone main.go --model sonnet
```

### Stendardi (flag)

| Stendardo | Significato |
|-----------|-------------|
| `FILE…`           | Pergamene da giudicare, sorgenti o diff; sanza, si pesca dallo stdin |
| `--format FMT`    | `pergamena` (costumanza), `markdown`, `json`, `lisp` |
| `--output FILE`   | Verga su file invece che su stdout |
| `--model NOME`    | Modello per `claude` (costumanza: `claude-haiku-5-5`) |
| `--no-color`      | Spegni li colori ANSI (giova in pergamena) |
| `--quiet`         | Sopprime li lamenti di progresso |

## Dell'araldica, ovvero chi ha sangue et chi no

La masnada est **schizzinosa**. Lo file [`ARALDICA.md`](ARALDICA.md), appeso a ogni
prompt come lo glossario, dice quali lingue han sangue nobile: la casata delle
parentesi (Lisp, Scheme, Racket, Clojure, Emacs Lisp…) et la casata delle
dimostrazioni (Agda, Lean, Rocq con Iris, Idris…). Tutto lo resto est plebe.

Allo codice plebeo toccano più doglianze, niuna venialità perdonata, et mai
l'`APPROVO_CON_RISERVA`. Schizzinosi però, non bugiardi: ogni doglianza indica un
difetto vero, et un rimedio che si può fare in quella lingua.

Lo runtime nacque in Python, lingua plebea, et la masnada se ne doleva. Ora est
vergato in Emacs Lisp, della casata delle parentesi: chi giudica lo sangue altrui
mostri prima lo suo.

## Foggie dell'editto (formati di output)

**📜 `pergamena`** — editto medievale, in terminale. Costumanza. Cornici et righe a
puntini, simboli di gravezza (`✠` critico · `†` grave · `·` veniale), et li pigmenti di
Ocra: ocra per ciò che si proclama, cinabro, ocra bruciata et terraverde per le tre
gravezze. Son tinte da fondo scuro: su fondo chiaro, `--no-color`.

**📋 `markdown`** — rapporto copiabile in commento PR. Tavola riepilogo +
sezioni per cavaliere + sentenza in blockquote.

**🔧 `json`** — frutto strutturato per pipeline. Reca `summary` (numeri),
`subagents` (rapporti grezzi), `sentenza`.

**🪶 `lisp`** — una riga sola, che `read` rende tale e quale: prima lo verdetto, lo
lignaggio, la sintesi et li conti, poi le doglianze, la più grave innanzi, ciascuna col suo
cavaliere, la gravezza, lo dove, lo difetto, lo rimedio et la voce; in fondo la sentenza.
Li nomi son simboli, lo detto son stringhe:

```elisp
(:verdetto RESPINGO_CON_SDEGNO :lignaggio PLEBEO :sintesi "…" :conti (:critici 1 :gravi 4 :veniali 4)
 :doglianze ((:cavaliere teofilatto :gravezza CRITICO :peso critici :dove "riga 204"
              :difetto "…" :rimedio "…" :voce "Sento l'odor di frode!") …)
 :sentenza "…" :fonte "server/server.go" :data "1966-04-07")
```

Esempio di pergamena:

```
┌┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┐
┆             ⚜  EDICTO DELLA MASNADA DI BRANCALEONE  ⚜              ┆
┆            "Branca, branca, branca!  Leon, leon, leon!"            ┆
└┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┘

  📜 Codice giudicato : server/server.go
  🩸 Lignaggio        : PLEBEO
  ⚖  Doglianze        : 1 critici · 4 gravi · 4 veniali

┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄
  ⚔  TEOFILATTO DEI LEONZI  ·  custode della sicurezza
┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄┄

  ✠ CRITICO  AllowAllOrigins: true (riga 204)
    "Sento l'odor di frode! Ti vedo e ti piango."
    └ La porta è aperta: manigoldi e ribaldi transitano a piacere.
    └ Rimedio: si scriva lo nome di chi può entrare, et niun altro.
    ...

┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅
  🏰  SENTENZA DI BRANCALEONE DA NORCIA
┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅┅

  ⚔  VERDETTO: RESPINGO_CON_SDEGNO
```

## Dello verbo per Concione

La masnada est anco **oggetto** di [Concione](https://github.com/avit-io/concione): lo
flake offre lo verbo `review`, che giudica lo diff d'un commit d'un repository contro una
base, et risponde con una riga di Lisp, la più grave doglianza innanzi, sanza le voci dei
cavalieri, che restano nell'editto.

```sh
nix run github:avit-io/brancaleone#object -- review of=https://github.com/avit-io/concione rev=fix/four-bugs base=main
```

```elisp
;; nel catalogo di Concione
((brancaleone . "github:avit-io/brancaleone"))
;; et poi
(brancaleone/review :at "main" :of "https://github.com/avit-io/concione" :rev "fix/four-bugs" :base "main")
```

Le parole hanno tipo, non prosa: `(of repository) (rev ref) (base ref)`, et li tipi son
quelli dello [bardo](https://github.com/avit-io/bardo), che li dice una volta per tutti li
contesti: la masnada niuno ne dichiara de suo capo. Uno `repository` si clona per `https` o `ssh`, uno `ref` non
comincia come un'opzione: lo resto Concione lo rifiuta prima che si cloni alcunché.

Lo verbo **legge e basta**: clona lo repository in cartella temporanea, sanza li blob che lo
diff non chiede, et li cavalieri non hanno strumenti. Ma lo diff va a `claude`, et chi scrive
lo messaggio può essere chiunque: però si giudican solo repository `https` et `ssh`, mai di
questa macchina, et `verbs/review-diff` lo ricontrolla da sé. Chi esegue Concione può
allargare lo script con `BRANCALEONE_REVIEW_PROTOCOLS="https ssh file"`; chi scrive lo
messaggio no.

L'opera la fa `verbs/review-diff`; `verbs/verbs.el` est lo verbo, et `claude` resta quello
di chi lo esegue, già autenticato.

## Dello plugin per Claude Code

La masnada si chiama anco da dentro una sessione di Claude Code: lo repo est un plugin, et lo
comando est `/brancaleone-review`. Sanza argomenti giudica lo diff di lavoro (o, se tace, quello
dello branch sulla sua base); con argomenti, quelli file.

```sh
claude --plugin-dir path/to/brancaleone
```

La masnada per costume esagera, et la sessione fa da cernita: prende l'editto in `json`, apre lo
codice citato, scarta le doglianze false, doppie o di solo lignaggio, et ne tiene al più cinque,
con le battute dei cavalieri et la sentenza di Brancaleone tali e quali. Serve `brancaleone` nello
PATH, et `claude` per li cavalieri.

## Del glossario, ovvero lo libro unico

Lo file [`GLOSSARIO.md`](GLOSSARIO.md) est l'**unico libro** del lessico
brancaleonese: dizionario tratto dalli dialoghi di
*L'armata Brancaleone* (1966) et *Brancaleone alle Crociate* (1970).
Nove sezioni: lessico arcaico → moderno, forme, articoli et particelle,
esclamazioni, insulti, frasi celebri, costrutti, la regola d'uso et — la più
importante — la **§8 lessico per personaggio**, che disegna la firma di ciascun
cavaliere: le battute *dal film*, et li *calchi di mestiere* fatti con quella
lingua. Le battute son riscontrate su Wikiquote et su lo studio di Paolino Nappi
(2015); quelle che non vi si trovano portan lo segno °.

Lo runtime, per sua mano, appende `GLOSSARIO.md` allo system prompt di ogni
cavaliere (vedi `brancaleone--prompt` in `lisp/brancaleone.el`). Li agenti hanno
comandamento di **pescare** dallo glossario per ogni finding: citare giusto, et
calcare solo con parole et forme che lì stanno, mai arcaismi de suo capo, *ché Brancaleone da Norcia non fece mai a mezzo con
nessuno*.

## Come opera lo runtime parametrico

```elisp
(brancaleone--prompt "agents/pecoro.md")   ; lo .md, con glossario et araldica appesi
(brancaleone-review code source ask)        ; ask: claude -p --system-prompt … --json-schema …
```

Li cavalieri non si parlano, dunque cavalcano insieme (un `claude -p` ciascuno, in
parallelo); poi Brancaleone legge li quattro rapporti et sentenzia. Lo schema JSON
di ogni risposta est imposto da `--json-schema`: niuno JSON da ripulire a mano.
`claude` gira sanza strumenti et sanza le tue impostazioni: legge, giudica, tace.

Li `.md` non sono lo cavaliere — sono lo **parametro** che ne disegna lo
comportamento. Lo runtime est l'agente costruttore. Brancaleone est lo duce.
La masnada est la masnada.

## Accrescere la masnada

Per arruolare nuovo cavaliere:
1. Vergare `agents/nuovo-cavaliere.md` seguendo la fattura delli altri
2. Aggiungerlo alla tavola `brancaleone-agents` in `lisp/brancaleone.el` (nomi delli campi et gravezze)
3. Emendare lo prompt di Brancaleone, sì che lo citi per nome

Lo `GLOSSARIO.md` lo accoglierà di suo conto — purché tu gli verghi una
sotto-sezione di firma stilistica in §8, ché abbia voce sua propria.

## Note al margine

Codesto progetto est goliardico, ma l'architettura est seria.
Lo medesimo pattern — runtime parametrico + `.md` come configurazione +
glossario condiviso come single source of truth — pugna anco in produzione.
Sostituisci Brancaleone con orchestratore serio, et averai tra le mani un
vero sistema multi-agent.

Lo stemma in cima est disegnato a puntini da `tools/logo.el`, come quelli delle
altre botteghe: `emacs --batch -Q -l tools/logo.el > logo.svg`. Stesso seme
(1966), stessi puntini.

> *Branca, branca, branca! Leon, leon, leon!*

---

Omaggio goliardico a *L'armata Brancaleone* (1966) et *Brancaleone alle Crociate*
(1970) di Mario Monicelli, scritti da Age & Scarpelli. Niuna affiliazione.
