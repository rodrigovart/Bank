#!/usr/bin/env python3
"""Junta a análise do agente ao relatório do QA.

Uso: qa-agent-report.py <saída do agente em JSON> <pasta do relatório>

Se o agente não terminou, o relatório dos testes continua valendo e avisa que faltou a análise.
"""
import json
import re
import sys
from pathlib import Path

MARKER = "<!-- agente -->"
SECRET = re.compile(
    r"gh[pousr]_\w{20,}|github_pat_\w{20,}|sk-[\w-]{20,}|AKIA[0-9A-Z]{16}|xox[abprs]-[\w-]{10,}"
    r"|eyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]*|-----BEGIN [A-Z ]*PRIVATE KEY-----"
)
RESULTS = {"ok": "✅", "problema": "❌", "não testado": "⏭️ não testado"}


def text(value):
    """O texto vem de um modelo que leu o PR: sem segredo, HTML, link, imagem, menção ou issue."""
    value = SECRET.sub("(segredo oculto)", " ".join(str(value).split())).replace("<", "&lt;")
    value = re.sub(r"([\\`*_\[\]|])", r"\\\1", value)
    # O caractere invisível quebra "@nome", "#123", "GH-123" e o link automático de um endereço ou e-mail.
    return re.sub(r"@(?=\w)|#(?=\d)|\bGH(?=-\d)|:(?=//)|\bwww(?=\.)",
                  lambda match: match.group() + "\u200b", value, flags=re.IGNORECASE)


def test_name(value):
    return re.sub(r"[^\w./()-]", "", str(value))


def problem_lines(problem, images):
    existed = " · já existia antes deste PR" if problem["existed_before"] else ""
    lines = [f"#### 🐞 {text(problem['title'])}", "", f"Gravidade {problem['severity']}{existed}", ""]
    lines += [f"{number}. {text(step)}" for number, step in enumerate(problem["steps"], 1)]
    lines += ["", f"- **Esperado:** {text(problem['expected'])}", f"- **Aconteceu:** {text(problem['actual'])}", ""]
    if problem["image"] in images:
        lines += [f'<img src="{{{{IMAGES}}}}/{problem["image"]}" width="260" alt="Tela com o problema">', ""]
    return lines


def analysis(result, images):
    lines = ["### Análise", "", text(result["summary"]), ""]
    for problem in result["problems"]:
        lines += problem_lines(problem, images)
    if result["failures"]:
        lines += ["**Por que os testes falharam**", ""]
        lines += [f"- `{test_name(f['test'])}`: **{f['cause']}**. {text(f['explanation'])}" for f in result["failures"]]
        lines += [""]
    if result["checks"]:
        lines += ["**O que mais foi testado**", "", "| Verificação | Resultado |", "|---|---|"]
        for check in result["checks"]:
            note = f" · {text(check['note'])}" if check.get("note") else ""
            lines.append(f"| {text(check['what'])} | {RESULTS[check['result']]}{note} |")
        lines += [""]
    return lines


def main(agent_output, report):
    path = Path(report, "report.md")
    if not path.exists():
        return
    try:
        result = json.loads(Path(agent_output).read_text())["structured_output"]
    except (OSError, ValueError, KeyError, TypeError):
        result = None

    body = path.read_text()
    if result:
        # O nome do arquivo vira endereço no comentário: só vale o que existe na pasta.
        images = {image.name for image in Path(report, "images").glob("*.jpg")}
        section = "\n".join(analysis(result, images))
        new = sum(not problem["existed_before"] for problem in result["problems"])
        if new and body.startswith("## ✅"):
            count = "1 problema" if new == 1 else f"{new} problemas"
            body = re.sub(r"^## ✅ QA: (.*)", rf"## ❌ QA: {count} no app, mas \1", body, count=1)
    else:
        section = "A análise do agente não terminou. O resultado abaixo é só dos testes prontos.\n"
    path.write_text(body.replace(MARKER, section, 1))


if __name__ == "__main__":
    main(*sys.argv[1:])
