"""La masnada senza claude: un finto `call` risponde secondo lo schema che riceve."""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "runtime"))
import review  # noqa: E402

calls = []


def fake(system, user, schema):
    calls.append((system, user))
    props = schema["properties"]
    if "findings" in props:
        item = props["findings"]["items"]["properties"]
        worst = item["severity"]["enum"][0]
        return {"congedo": "", "findings": [dict({k: k for k in item}, severity=worst)]}
    return {"lignaggio": "PLEBEO", "mood": "cupo", "sintesi": "s", "verdetto": "RESPINGO_CON_SDEGNO",
            "sentenza": "Sangue di Giuda!", "ordine_alla_masnada": "In marcia!"}


results, sentenza = review.run_review("package main", "main.go", call=fake, quiet=True)

# Ogni cavaliere ha il suo .md, e ogni prompt porta glossario e araldica.
assert list(results) == list(review.AGENTS)
assert len(calls) == len(review.AGENTS) + 1
assert all("GLOSSARIO" in system and "ARALDICA" in system for system, _ in calls)
assert all("main.go" in user for _, user in calls)
# Brancaleone legge tutti i rapporti.
assert all(name.upper() in calls[-1][1] for name in review.AGENTS)

# La gravezza si conta per posizione, qualunque nome le dia il cavaliere.
assert review.count_findings(results) == {"CRITICI": 4, "GRAVI": 0, "VENIALI": 0}

for text in (review.render_pergamena(results, sentenza, "main.go", use_color=False),
             review.render_markdown(results, sentenza, "main.go")):
    assert "PLEBEO" in text and "RESPINGO_CON_SDEGNO" in text and "\033[" not in text
    assert all(meta["head"] in text for meta in review.AGENTS.values())
assert json.loads(review.render_json(results, sentenza, "main.go"))["summary"]["CRITICI"] == 4

print("ok")
