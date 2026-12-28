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


def image_tag(image, width):
    name, file = image
    # O agente também dá nome a capturas: nada de HTML, menção ou link.
    name = re.sub(r"[^\w ./()-]", "", name)
    return f'<img src="{{{{IMAGES}}}}/{file}" width="{width}" alt="{name}" title="{name}">'


def failure_section(title, cases, failure_images):
    if not cases:
        return []
    lines = [f"### {title}", ""]
    for case in cases:
        message = next((n["name"] for n in nodes(case, "Failure Message")), "Sem mensagem.")
        message = message.split("\nPossibly caused by runtime issues")[0]
        lines += [f"**`{case['nodeIdentifier']}`**", "", "```", message.replace("```", "'''")[:800], "```", ""]
        if case["nodeIdentifier"] in failure_images:
            lines += [image_tag(failure_images[case["nodeIdentifier"]], 260), ""]
    return lines


def performance_section(bundle):
    """Média de cada medida dos testes de desempenho. Só informa: a máquina do CI oscila."""
    rows = []
    for test in json.loads(xcresult("get", "test-results", "metrics", "--path", bundle) or "[]"):
        for run in test["testRuns"]:
            for metric in run["metrics"]:
                values = metric["measurements"]
                if values:
                    average = f"{sum(values) / len(values):.2f} {metric['unitOfMeasurement']}".replace(".", ",")
                    rows.append(f"| `{test['testIdentifier']}` | {metric['displayName']} | {average} |")
    if not rows:
        return []
    return ["### Desempenho", "", "| Teste | Medida | Média |", "|---|---|---|", *rows, ""]


def export_images(bundle, output):
    """Converte as capturas para JPEG pequeno.

    Devolve as telas, em [(nome, arquivo)], e a tela de cada falha, em {teste: (nome, arquivo)}.
    """
    screens, failures = {}, {}
    with tempfile.TemporaryDirectory() as folder:
        xcresult("export", "attachments", "--path", bundle, "--output-path", folder)
        tests = json.loads(Path(folder, "manifest.json").read_text())
        attachments = [(test["testIdentifier"], a) for test in tests for a in test["attachments"]]
        for test, attachment in sorted(attachments, key=lambda pair: pair[1].get("timestamp", 0)):
            source = Path(folder, attachment["exportedFileName"])
            if source.suffix.lower() not in {".png", ".jpg", ".jpeg", ".heic"}:
                continue
            # O Xcode acrescenta "_0_<UUID>" ao nome dado no teste.
            name = re.sub(r"_\d+_[0-9A-F-]{36}$", "", Path(attachment["suggestedHumanReadableName"]).stem)
            # `UITestCase` chama de "falha" a tela no momento do erro.
            is_failure = name == "falha"
            if is_failure:
                name = f"falha {test}"
            ascii_name = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode()
            file = re.sub(r"[^A-Za-z0-9]+", "-", ascii_name).strip("-").lower() + ".jpg"
            output.mkdir(parents=True, exist_ok=True)
            subprocess.run(
                ["sips", "-s", "format", "jpeg", "-Z", "900", str(source), "--out", str(output / file)],
                check=True, capture_output=True,
            )
            if is_failure:
                failures[test] = (name, file)
            else:
                screens[file] = name
    return [(name, file) for file, name in screens.items()], failures


def main(bundle, output):
    output = Path(output)
    output.mkdir(parents=True, exist_ok=True)
    results = json.loads(xcresult("get", "test-results", "tests", "--path", bundle))
    cases = [case for node in results["testNodes"] for case in nodes(node, "Test Case")]
    failed = [case for case in cases if case["result"] == "Failed"]
    flaky = [case for case in cases if is_flaky(case)]
    screens, failure_images = export_images(bundle, output / "images")

    if not cases:
        title = "⚠️ QA: nenhum teste de interface rodou"
    elif failed:
        title = f"❌ QA: testes de interface com falha: {len(failed)} de {len(cases)}"
    else:
        title = f"✅ QA: os {len(cases)} testes de interface passaram"

    lines = [f"## {title}", ""]
    for device in results.get("devices", [])[:1]:
        lines += [f"{device['deviceName']}, iOS {device['osVersion']}", ""]
    # O agente escreve a análise dele neste ponto.
    lines += ["<!-- agente -->", ""]
    lines += failure_section("Falhas", failed, failure_images)
    lines += failure_section("Instáveis: só passaram na segunda tentativa", flaky, failure_images)
    try:
        lines += performance_section(bundle)
    except (subprocess.CalledProcessError, ValueError, KeyError, TypeError) as error:
        # Só informa: sem ela, as falhas e as capturas ainda precisam chegar ao PR.
        print(f"::warning::O relatório saiu sem os tempos de desempenho: {error!r}")
    if screens:
        lines += [f"<details><summary>Capturas de tela ({len(screens)})</summary>", ""]
        lines += [image_tag(image, 180) for image in screens]
        lines += ["", "</details>", ""]
    lines += ["<details><summary>Testes</summary>", "", "| Teste | Resultado | Tempo |", "|---|---|---|"]
    for case in cases:
        result = "🔁 instável" if is_flaky(case) else {"Passed": "✅", "Failed": "❌"}.get(case["result"], case["result"])
        lines.append(f"| `{case['nodeIdentifier']}` | {result} | {case.get('duration', '')} |")
    lines += ["", "</details>", "", ""]
    (output / "report.md").write_text("\n".join(lines))


if __name__ == "__main__":
    main(*sys.argv[1:])
