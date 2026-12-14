---
description: La masnada giudica il diff (o i file dati); tieni solo le doglianze vere, al più cinque.
argument-hint: "[FILE…]"
allowed-tools: Bash(brancaleone:*), Bash(git diff:*), Bash(git rev-parse:*), Bash(git symbolic-ref:*), Read, Grep, Glob
---

Fai giudicare il codice alla masnada di Brancaleone, poi fai da filtro: la masnada per costume esagera
(l'ARALDICA le chiede più doglianze sul codice "plebeo"), e a chi legge serve solo quello che è vero.

## 1. Il bersaglio

- Argomenti dati (`$ARGUMENTS`): sono file. `brancaleone $ARGUMENTS --format json --quiet`.
- Nessun argomento: il diff di lavoro, `git diff HEAD | brancaleone --format json --quiet`.
  Se `git diff HEAD` è vuoto, il diff del branch sulla sua base:
  `git diff "$(git symbolic-ref --short refs/remotes/origin/HEAD)"...HEAD | brancaleone --format json --quiet`.
  Se è vuoto anche quello, dillo e fermati.

Il formato è sempre `json`: la pergamena ha i colori ANSI e il markdown non si filtra. Se `brancaleone` non c'è
nello PATH, dillo e fermati (serve `claude` nello PATH, e il comando: `nix run github:avit-io/brancaleone`).

## 2. Il filtro

Nel JSON, `subagents` ha i rapporti dei quattro cavalieri (`findings`, ciascuno con gravità e luogo) e `sentenza`
quella del duce. Per ogni doglianza:

- apri il codice che cita e controlla che il difetto ci sia davvero;
- scarta i falsi positivi, i doppioni tra cavalieri (tieni la versione più precisa) e le doglianze di solo
  lignaggio o di gusto, senza un difetto concreto;
- gravità tua, non loro: un critico che non lo è scende.

Tieni **al più cinque** doglianze, le più gravi tra quelle vere. Meglio due vere che cinque gonfie; zero va bene.

## 3. La resa

In italiano corrente, breve:

1. una riga: quante doglianze la masnada ha levato e quante ne restano dopo il filtro;
2. una tabella: cavaliere · dove (`file:riga`) · difetto · rimedio, e sotto ogni riga la battuta del cavaliere
   tale e quale;
3. il verdetto e la sentenza di Brancaleone, tali e quali (sono il colore, non si ritoccano), con una riga tua
   se il verdetto è più severo del codice filtrato.

Non correggere nulla: è un giudizio, non un rimedio.
