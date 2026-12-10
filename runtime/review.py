"""
brancaleone: runtime parametrico
================================
Carica i .md come system prompt, chiama `claude -p` (headless) una volta per
cavaliere, poi una per Brancaleone, e rende la sentenza.

Solo libreria standard. `claude` si prende dal PATH, con il login di chi lo lancia.

Uso:
    brancaleone main.go
    brancaleone lisp/sum.el test/sum-test.el
    git diff main | brancaleone --format markdown
"""

import argparse
import json
import subprocess
import sys
import textwrap
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).parent.parent
ORCHESTRATOR = ROOT / "orchestrator" / "brancaleone.md"
# Appesi a ogni prompt: il lessico, e il lignaggio delle lingue.
COMMON = [ROOT / "GLOSSARIO.md", ROOT / "ARALDICA.md"]
# Cinque chiamate per review, di poco ragionamento e molta parlata: basta il piccolo.
MODEL = "claude-haiku-5-5"

# Un cavaliere: il suo .md è agents/<nome>.md. `fields` sono i nomi che lui dà a
# voce, problema e rimedio; `severities` vanno dalla più grave alla più lieve.
AGENTS = {
    "teofilatto": {
        "head": "⚔  TEOFILATTO DEI LEONZI", "role": "custode della sicurezza", "domain": "sicurezza",
        "fields": ("sospetto", "accusa", "rimedio"),
        "severities": ("CRITICO", "GRAVE", "VENIALE"),
    },
    "zenone": {
        "head": "✠  ABATE ZENONE", "role": "inquisitore delle dipendenze", "domain": "dipendenze",
        "fields": ("anatema", "giudizio", "penitenza"),
        "severities": ("ERESIA", "PECCATO_GRAVE", "PECCATO_VENIALE"),
    },
    "pecoro": {
        "head": "⚠  PECORO", "role": "tremebondo dei test", "domain": "test",
        "fields": ("lamento", "problema", "richiesta"),
        "severities": ("PANICO", "PREOCCUPAZIONE", "DUBBIO"),
    },
    "matelda": {
        "head": "⚜  MATELDA", "role": "giudice dello stile", "domain": "stile",
        "fields": ("esclamazione", "critica", "prescrizione"),
        "severities": ("ORRORE", "DISPIACERE", "RISERVA"),
    },
}

# Per posizione nella lista `severities`: (nome, colore, simbolo, pallino markdown).
TIERS = [("CRITICI", "RED", "✠", "🔴"), ("GRAVI", "YELLOW", "†", "🟠"), ("VENIALI", "GREEN", "·", "🟢")]

VERDICTS = {
    "APPROVO_CON_RISERVA": ("⚖", "GREEN"),
    "SOSPENDO_IL_GIUDIZIO": ("⏳", "YELLOW"),
    "RESPINGO_CON_SDEGNO": ("⚔", "RED"),
}

ANSI = {
    "RED": "\033[31m", "YELLOW": "\033[33m", "GREEN": "\033[32m", "CYAN": "\033[36m",
    "BOLD": "\033[1m", "DIM": "\033[2m", "RESET": "\033[0m",
}


# ---------------------------------------------------------------------------
# Schemi: `claude --json-schema` li impone, niente JSON da ripulire a mano
# ---------------------------------------------------------------------------

def _object(properties: dict) -> dict:
    return {"type": "object", "properties": properties,
            "required": list(properties), "additionalProperties": False}


def agent_schema(meta: dict) -> dict:
    string = {"type": "string"}
    finding = {"target": string, "severity": {"enum": list(meta["severities"])}}
    finding.update({field: string for field in meta["fields"]})
    return _object({"congedo": string, "findings": {"type": "array", "items": _object(finding)}})


SENTENZA_SCHEMA = _object({
    "lignaggio": {"enum": ["NOBILE", "PLEBEO"]},
    "mood": {"type": "string"},
    "sintesi": {"type": "string"},
    "verdetto": {"enum": list(VERDICTS)},
    "sentenza": {"type": "string"},
    "ordine_alla_masnada": {"type": "string"},
})


# ---------------------------------------------------------------------------
# Pipeline
# ---------------------------------------------------------------------------

def load_prompt(path: Path) -> str:
    """Il .md del personaggio, con glossario e araldica appesi."""
    return "\n\n---\n\n".join(p.read_text(encoding="utf-8") for p in [path, *COMMON])


def call_claude(system: str, user: str, schema: dict, model: str | None = None) -> dict:
    """L'unico punto dove si esce: una chiamata a `claude -p`, senza strumenti né impostazioni."""
    cmd = ["claude", "-p", "--system-prompt", system, "--json-schema", json.dumps(schema),
           "--output-format", "json", "--tools", "", "--setting-sources", "",
           "--strict-mcp-config", "--disable-slash-commands", "--no-session-persistence"]
    if model:
        cmd += ["--model", model]
    try:
        proc = subprocess.run(cmd, input=user, capture_output=True, text=True)
    except FileNotFoundError:
        sys.exit("Manca `claude` nel PATH: serve Claude Code, già autenticato.")
    try:
        # L'ultima riga è il risultato: prima possono esserci avvisi.
        envelope = json.loads(proc.stdout.strip().splitlines()[-1])
    except (IndexError, json.JSONDecodeError):
        sys.exit(f"claude non ha risposto in JSON:\n{proc.stdout}{proc.stderr}")
    if envelope.get("is_error") or "structured_output" not in envelope:
        sys.exit(f"claude ha fallito: {envelope.get('result', proc.stderr)}")
    return envelope["structured_output"]


def run_review(code: str, source: str, call=call_claude, quiet: bool = False) -> tuple[dict, dict]:
    def say(text):
        if not quiet:
            print(text, file=sys.stderr)

    user = f"Esamina questo codice (origine: {source}):\n\n```\n{code}\n```"

    def review(name):
        say(f"⚔  {name} esamina il codice...")
        return call(load_prompt(ROOT / "agents" / f"{name}.md"), user, agent_schema(AGENTS[name]))

    # I cavalieri non si parlano: vanno insieme.
    with ThreadPoolExecutor() as pool:
        results = dict(zip(AGENTS, pool.map(review, AGENTS)))

    say("🏰  Brancaleone delibera la sentenza...")
    reports = "\n\n".join(
        f"RAPPORTO DI {name.upper()} ({AGENTS[name]['domain']}):\n{json.dumps(report, ensure_ascii=False)}"
        for name, report in results.items())
    sentenza = call(
        load_prompt(ORCHESTRATOR),
        f"Codice giudicato: {source}\n\nHai ricevuto i rapporti della tua masnada. "
        f"Emetti la sentenza finale.\n\n{reports}",
        SENTENZA_SCHEMA)
    return results, sentenza


# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------

def tier(name: str, severity: str) -> tuple:
    severities = AGENTS[name]["severities"]
    return TIERS[severities.index(severity)] if severity in severities else ("?", "RESET", "?", "?")


def count_findings(results: dict) -> dict:
    counts = {t[0]: 0 for t in TIERS}
    for name, report in results.items():
        for f in report.get("findings", []):
            label = tier(name, f.get("severity", ""))[0]
            if label in counts:
                counts[label] += 1
    return counts


def wrap(text: str, width: int) -> list[str]:
    return textwrap.wrap(text, width=width) or [""]


def render_pergamena(results: dict, sentenza: dict, source: str, use_color: bool = True) -> str:
    def c(s, name):
        return f"{ANSI[name]}{s}{ANSI['RESET']}" if use_color else s

    W = 70
    out = []

    def boxed(*lines):
        out.append(c("╔" + "═" * (W - 2) + "╗", "BOLD"))
        for line, color in lines:
            out.append(c("║", "BOLD") + (c(line.center(W - 2), color) if color else line.center(W - 2))
                       + c("║", "BOLD"))
        out.append(c("╚" + "═" * (W - 2) + "╝", "BOLD"))

    def paragraph(label, text, color=None):
        if text:
            out.append(f"  {label}")
            out.extend(f"     {c(line, color) if color else line}" for line in wrap(text, W - 6))
            out.append("")

    boxed(("", None), ("⚜  EDICTO DELLA MASNADA DI BRANCALEONE  ⚜", None),
          ('"Branca, branca, branca!  Leon, leon, leon!"', "DIM"), ("", None))
    out.append("")

    counts = count_findings(results)
    out.append(f"  📜 Codice giudicato : {c(source, 'BOLD')}")
    out.append(f"  📅 Anno del Signore : {datetime.now().strftime('%Y-%m-%d')}")
    out.append(f"  🩸 Lignaggio        : {sentenza.get('lignaggio', '?')}")
    out.append(f"  ⚖  Doglianze        : {counts['CRITICI']} critici · {counts['GRAVI']} gravi"
               f" · {counts['VENIALI']} veniali")
    out.append("")

    for name, meta in AGENTS.items():
        report = results.get(name, {})
        voice, issue, fix = meta["fields"]
        out.append(c("─" * W, "DIM"))
        out.append(f"  {c(meta['head'], 'BOLD')}  ·  {c(meta['role'], 'DIM')}")
        out.append(c("─" * W, "DIM"))
        out.append("")

        for f in report.get("findings", []):
            sev = f.get("severity", "?")
            _, color, sym, _ = tier(name, sev)
            out.append(f"  {c(sym, color)} {c(sev, color)}  {c(f.get('target', '?'), 'BOLD')}")
            if f.get(voice):
                out.extend(f"    {c(line, 'DIM')}" for line in wrap(f'"{f[voice]}"', W - 6))
            for text, color in ((f.get(issue), None), (f.get(fix) and f"Rimedio: {f[fix]}", "CYAN")):
                for i, line in enumerate(wrap(text, W - 8) if text else []):
                    line = ("    └ " if i == 0 else "      ") + line
                    out.append(c(line, color) if color else line)
            out.append("")

        if report.get("congedo"):
            out.extend(f"  {c(line, 'DIM')}" for line in wrap(f'"{report["congedo"]}"', W - 4))
            out.append("")

    out.append(c("═" * W, "BOLD"))
    out.append(f"  {c('🏰  SENTENZA DI BRANCALEONE DA NORCIA', 'BOLD')}")
    out.append(c("═" * W, "BOLD"))
    out.append("")

    verdict = sentenza.get("verdetto", "?")
    sym, color = VERDICTS.get(verdict, ("?", "RESET"))
    out.append(f"  {c(sym + '  VERDETTO: ' + verdict, color)}")
    out.append("")
    paragraph("🎭 Stato d'animo:", sentenza.get("mood"))
    paragraph("📋 Sintesi:", sentenza.get("sintesi"))
    paragraph("⚖  Sentenza:", sentenza.get("sentenza"), "BOLD")
    paragraph("⚔  Ordine alla masnada:", sentenza.get("ordine_alla_masnada"))

    boxed(("Branca, branca, branca!", "DIM"), ("Leon,   leon,   leon!", "DIM"))
    return "\n".join(out)


def render_markdown(results: dict, sentenza: dict, source: str) -> str:
    verdict = sentenza.get("verdetto", "?")
    counts = count_findings(results)
    out = [
        "# 🏰 Editto della Masnada di Brancaleone", "",
        '> *"Branca, branca, branca! Leon, leon, leon!"*', "",
        f"**Codice giudicato:** `{source}`  ",
        f"**Anno del Signore:** {datetime.now().strftime('%Y-%m-%d')}  ",
        f"**Lignaggio:** {sentenza.get('lignaggio', '?')}  ",
        f"**Verdetto:** {VERDICTS.get(verdict, ('?',))[0]} **{verdict}**", "",
        "## 📊 Riepilogo delle doglianze", "",
        "| Severità | Conteggio |", "|----------|----------:|",
        *(f"| {dot} {label.capitalize()} | {counts[label]} |" for label, _, _, dot in TIERS),
        "", "---", "",
    ]

    for name, meta in AGENTS.items():
        report = results.get(name, {})
        voice, issue, fix = meta["fields"]
        out += [f"## {meta['head']} — {meta['domain'].capitalize()}", ""]
        for f in report.get("findings", []):
            sev = f.get("severity", "?")
            out += [f"### {tier(name, sev)[2]} `{sev}` · {f.get('target', '?')}", ""]
            if f.get(voice):
                out += [f'> *"{f[voice]}"*', ""]
            if f.get(issue):
                out += [f"**Problema:** {f[issue]}", ""]
            if f.get(fix):
                out += [f"**Rimedio:** {f[fix]}", ""]
        if report.get("congedo"):
            out += [f'*"{report["congedo"]}"*', ""]

    out += ["---", "", "## 🏰 Sentenza di Brancaleone da Norcia", "",
            f"**Stato d'animo:** {sentenza.get('mood', '?')}", ""]
    if sentenza.get("sintesi"):
        out += [f"**Sintesi:** {sentenza['sintesi']}", ""]
    if sentenza.get("sentenza"):
        out += ["**Sentenza solenne:**", "", f"> {sentenza['sentenza']}", ""]
    if sentenza.get("ordine_alla_masnada"):
        out += ["**Ordine alla masnada:**", "", f"> {sentenza['ordine_alla_masnada']}", ""]
    out += ["---", "", "*Branca, branca, branca! Leon, leon, leon!*"]
    return "\n".join(out)


def render_json(results: dict, sentenza: dict, source: str) -> str:
    return json.dumps({
        "source": source,
        "date": datetime.now().isoformat(timespec="seconds"),
        "summary": count_findings(results),
        "subagents": results,
        "sentenza": sentenza,
    }, ensure_ascii=False, indent=2)


# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(prog="brancaleone",
                                     description="code review per mano della masnada")
    parser.add_argument("files", nargs="*", metavar="FILE",
                        help="sorgenti o diff da giudicare; senza, si legge lo stdin")
    parser.add_argument("--format", choices=["pergamena", "markdown", "json"], default="pergamena")
    parser.add_argument("--output", help="scrivi su file invece che su stdout")
    parser.add_argument("--model", default=MODEL, help=f"modello per claude (default: {MODEL})")
    parser.add_argument("--no-color", action="store_true", help="niente colori ANSI")
    parser.add_argument("--quiet", action="store_true", help="niente progresso su stderr")
    args = parser.parse_args()

    if args.files:
        source = ", ".join(args.files)
        texts = [Path(f).read_text(encoding="utf-8") for f in args.files]
        # Più pergamene: ciascuna col suo nome, ché Pecoro veda il codice accanto ai suoi test.
        code = texts[0] if len(texts) == 1 else "\n\n".join(
            f"=== {name} ===\n{text}" for name, text in zip(args.files, texts))
    elif sys.stdin.isatty():
        parser.error("niuna pergamena: dammi dei file, o porgimi il codice dallo stdin")
    else:
        source, code = "<stdin>", sys.stdin.read()
    if not code.strip():
        sys.exit("Nessun codice da giudicare.")

    def call(system, user, schema):
        return call_claude(system, user, schema, model=args.model)

    results, sentenza = run_review(code, source, call=call, quiet=args.quiet)

    if args.format == "pergamena":
        output = render_pergamena(results, sentenza, source,
                                  use_color=not (args.no_color or args.output) and sys.stdout.isatty())
    elif args.format == "markdown":
        output = render_markdown(results, sentenza, source)
    else:
        output = render_json(results, sentenza, source)

    if args.output:
        Path(args.output).write_text(output, encoding="utf-8")
        if not args.quiet:
            print(f"📜 Verdetto salvato in {args.output}", file=sys.stderr)
    else:
        print(output)


if __name__ == "__main__":
    main()
