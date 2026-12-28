#!/usr/bin/env python3
"""Transforma o resultado dos testes de interface em um comentário de PR.

Uso: qa-report.py <resultado.xcresult> <pasta de saída>

Gera `report.md` e `images/`. O endereço das imagens entra depois, no lugar de {{IMAGES}}.
"""
import json
import re
import subprocess
import sys
import tempfile
import unicodedata
from pathlib import Path


def xcresult(*args):
    return subprocess.run(["xcrun", "xcresulttool", *args], check=True, capture_output=True, text=True).stdout


def nodes(node, kind):
    if node["nodeType"] == kind:
        yield node
    for child in node.get("children", []):
        yield from nodes(child, kind)


def is_flaky(case):
    return case["result"] == "Passed" and any(n["result"] == "Failed" for n in nodes(case, "Repetition"))


def failure_section(title, cases):
    if not cases:
        return []
    lines = [f"### {title}", ""]
    for case in cases:
        message = next((n["name"] for n in nodes(case, "Failure Message")), "Sem mensagem.")
        message = message.split("\nPossibly caused by runtime issues")[0]
        lines += [f"**`{case['nodeIdentifier']}`**", "", "```", message.replace("```", "'''")[:800], "```", ""]
    return lines


def export_images(bundle, output):
    """Converte as capturas para JPEG pequeno e devolve [(nome, arquivo)], com as falhas primeiro."""
    images = {}
    with tempfile.TemporaryDirectory() as folder:
        xcresult("export", "attachments", "--path", bundle, "--output-path", folder)
        attachments = [a for test in json.loads(Path(folder, "manifest.json").read_text()) for a in test["attachments"]]
        for attachment in sorted(attachments, key=lambda a: a.get("timestamp", 0)):
            source = Path(folder, attachment["exportedFileName"])
            if source.suffix.lower() not in {".png", ".jpg", ".jpeg", ".heic"}:
                continue
            # O Xcode acrescenta "_0_<UUID>" ao nome dado no teste.
            name = re.sub(r"_\d+_[0-9A-F-]{36}$", "", Path(attachment["suggestedHumanReadableName"]).stem)
            ascii_name = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode()
            file = re.sub(r"[^A-Za-z0-9]+", "-", ascii_name).strip("-").lower() + ".jpg"
            output.mkdir(parents=True, exist_ok=True)
            subprocess.run(
                ["sips", "-s", "format", "jpeg", "-Z", "900", str(source), "--out", str(output / file)],
                check=True, capture_output=True,
            )
            images[file] = name
    return sorted(((name, file) for file, name in images.items()), key=lambda image: not image[1].startswith("falha"))


def main(bundle, output):
    output = Path(output)
    output.mkdir(parents=True, exist_ok=True)
    results = json.loads(xcresult("get", "test-results", "tests", "--path", bundle))
    cases = [case for node in results["testNodes"] for case in nodes(node, "Test Case")]
    failed = [case for case in cases if case["result"] == "Failed"]
    flaky = [case for case in cases if is_flaky(case)]
    images = export_images(bundle, output / "images")

    if not cases:
        title = "⚠️ QA: nenhum teste de interface rodou"
    elif failed:
        title = f"❌ QA: testes de interface com falha: {len(failed)} de {len(cases)}"
    else:
        title = f"✅ QA: os {len(cases)} testes de interface passaram"

    lines = [f"## {title}", ""]
    for device in results.get("devices", [])[:1]:
        lines += [f"{device['deviceName']}, iOS {device['osVersion']}", ""]
    lines += failure_section("Falhas", failed)
    lines += failure_section("Instáveis: só passaram na segunda tentativa", flaky)
    if images:
        lines += [f"<details><summary>Capturas de tela ({len(images)})</summary>", ""]
        lines += [f'<img src="{{{{IMAGES}}}}/{file}" width="180" alt="{name}" title="{name}">' for name, file in images]
        lines += ["", "</details>", ""]
    lines += ["<details><summary>Testes</summary>", "", "| Teste | Resultado | Tempo |", "|---|---|---|"]
    for case in cases:
        result = "🔁 instável" if is_flaky(case) else {"Passed": "✅", "Failed": "❌"}.get(case["result"], case["result"])
        lines.append(f"| `{case['nodeIdentifier']}` | {result} | {case.get('duration', '')} |")
    lines += ["", "</details>", "", ""]
    (output / "report.md").write_text("\n".join(lines))


if __name__ == "__main__":
    main(*sys.argv[1:])
