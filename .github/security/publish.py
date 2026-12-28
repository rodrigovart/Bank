#!/usr/bin/env python3
"""Publica a auditoria de segurança.

Uso: publish.py <triagem.json>. Recebe GH_TOKEN, REPO e RUN_URL pelo ambiente.

Com PR no ambiente, comenta no PR e não abre issues: o código ainda pode mudar. Sem PR, abre uma
issue por achado novo e atualiza a issue com o resultado do OWASP Mobile Top 10.
"""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

LIMIT = 5
SEVERITIES = ["crítica", "alta", "média", "baixa"]
RESULTS = {"falha": "❌ falha", "ok": "✅ ok", "não se aplica": "➖ não se aplica", "não testado": "⏭️ não testado"}
TOP10 = {
    "M1": "Uso indevido de credenciais", "M2": "Cadeia de fornecimento", "M3": "Autenticação e autorização",
    "M4": "Validação de entrada e saída", "M5": "Comunicação insegura", "M6": "Privacidade",
    "M7": "Proteção do binário", "M8": "Configuração insegura", "M9": "Armazenamento inseguro",
    "M10": "Criptografia insuficiente",
}
AUDIT_MARKER = "<!-- auditoria -->"
# O prompt já proíbe copiar segredos. Esta é a segunda barreira, porque as issues são públicas.
SECRET = re.compile(
    r"gh[pousr]_\w{20,}|github_pat_\w{20,}|sk-[\w-]{20,}|AKIA[0-9A-Z]{16}|xox[abprs]-[\w-]{10,}"
    r"|eyJ[\w-]{10,}\.[\w-]{10,}\.[\w-]*|-----BEGIN [A-Z ]*PRIVATE KEY-----"
)


def text(value):
    """O texto vem de um modelo que leu o código: sem segredo, HTML, link, menção ou referência a issue."""
    value = SECRET.sub("(segredo oculto)", " ".join(str(value).split())).replace("<", "&lt;")
    value = re.sub(r"([\\`*_\[\]|])", r"\\\1", value)
    # O caractere invisível quebra "@nome", "#123", "GH-123" e o link automático de um endereço ou e-mail.
    return re.sub(r"@(?=\w)|#(?=\d)|\bGH(?=-\d)|:(?=//)|\bwww(?=\.)",
                  lambda match: match.group() + "\u200b", value, flags=re.IGNORECASE)


def issue_title(finding):
    return SECRET.sub("(segredo oculto)", " ".join(finding["title"].split()))[:200]


def api(path, *args, body=None):
    command = ["gh", "api", f"repos/{os.environ['REPO']}/{path}", *args]
    if body is not None:
        command += ["--input", "-"]
    result = subprocess.run(command, input=json.dumps(body) if body is not None else None,
                            check=True, capture_output=True, text=True)
    return json.loads(result.stdout)


def read_all(path):
    """Lê todas as páginas. `--paginate` devolve uma lista por página, e `--slurp` junta todas."""
    return [item for page in api(path, "--paginate", "--slurp") for item in page]


def finding_body(finding):
    steps = [f"{number}. {text(step)}" for number, step in enumerate(finding["steps"], 1)]
    return "\n".join([
        f"**Gravidade {finding['severity']}** · {finding['owasp']} {TOP10[finding['owasp']]} · "
        f"encontrado em: {', '.join(finding['sources']) or 'análise'}", "",
        f"**Onde:** {text(finding['location'])}", "",
        f"**Quem ataca:** {text(finding['attacker'])}", "",
        "**Como:**", "", *steps, "",
        f"**O que ganha:** {text(finding['impact'])}", "",
        f"**Evidência:** {text(finding['evidence'])}", "",
        f"**Correção sugerida:** {text(finding['fix'])}", "",
        f"**Pronto quando:** {text(finding['done_when'])}", "",
    ])


def audit_lines(triage, reported):
    results = {item["id"]: item for item in triage["top10"]}
    lines = [text(triage["summary"]), "", "| OWASP Mobile Top 10 | Resultado | Motivo |", "|---|---|---|"]
    for key, name in TOP10.items():
        item = results.get(key, {"result": "não testado", "reason": "A análise não respondeu este item."})
        lines.append(f"| {key} {name} | {RESULTS[item['result']]} | {text(item['reason'])} |")
    lines += ["", *reported]
    if triage["discarded"]:
        lines += ["", "<details><summary>Descartados na conferência</summary>", ""]
        lines += [f"- {text(item['title'])}: {text(item['reason'])}" for item in triage["discarded"]]
        lines += ["", "</details>"]
    lines += ["", "Com e sem o código-fonte, lendo o app e atacando ele no simulador. Se uma análise não rodou, o resumo avisa.",
              f"[Ver a execução]({os.environ['RUN_URL']})."]
    return lines


def upsert(items, create_path, update_path, marker, body):
    """Atualiza o texto anterior da automação ou cria um."""
    previous = next((i for i in items if i["user"]["login"] == "github-actions[bot]"
                     and (i.get("body") or "").startswith(marker)), None)
    if previous:
        return api(update_path.format(previous), "-X", "PATCH", body=body)
    return api(create_path, "-X", "POST", body=body)


def main(path):
    triage = json.loads(Path(path).read_text())
    findings = sorted(triage["findings"], key=lambda finding: SEVERITIES.index(finding["severity"]))
    summary = os.environ.get("GITHUB_STEP_SUMMARY", os.devnull)

    if os.environ.get("PR"):
        reported = [f"### {text(f['title'])}\n\n{finding_body(f)}" for f in findings]
        body = "\n".join([AUDIT_MARKER, "## Auditoria de segurança", "",
                          *audit_lines(triage, reported or ["Nenhum achado."])])
        comments = read_all(f"issues/{os.environ['PR']}/comments?per_page=100")
        upsert(comments, f"issues/{os.environ['PR']}/comments", "issues/comments/{0[id]}", AUDIT_MARKER, {"body": body[:65000]})
    else:
        issues = read_all("issues?labels=security&state=all&per_page=100")
        # Uma nova execução do job recebe a mesma triagem: o que ela já abriu é reconhecido pelo título.
        numbers = {issue["title"].casefold(): issue["number"] for issue in issues}
        for finding in findings:
            finding["known_issue"] = finding["known_issue"] or numbers.get(issue_title(finding).casefold())
        new = [finding for finding in findings if not finding["known_issue"]]
        reported = ["**Achados**", ""] if findings else ["Nenhum achado."]
        reported += [f"- #{f['known_issue']}: {text(f['title'])} (já registrado)" for f in findings if f["known_issue"]]
        for finding in new[:LIMIT]:
            issue = api("issues", "-X", "POST", body={
                "title": issue_title(finding),
                "body": finding_body(finding) + f"\n[Execução que encontrou]({os.environ['RUN_URL']}).",
                "labels": ["security"],
                "type": "Bug",
            })
            reported.append(f"- #{issue['number']}: {text(finding['title'])} (nova)")
        if len(new) > LIMIT:
            reported.append(f"- Mais {len(new) - LIMIT}, de gravidade menor, ficam para a próxima auditoria.")
        body = "\n".join([AUDIT_MARKER, *audit_lines(triage, reported)])
        payload = {"title": "Auditoria de segurança: OWASP Mobile Top 10", "body": body[:65000],
                   "labels": ["security"], "type": "Task"}
        upsert([issue for issue in issues if issue["state"] == "open"], "issues", "issues/{0[number]}", AUDIT_MARKER, payload)

    with open(summary, "a") as file:
        file.write(body + "\n")


if __name__ == "__main__":
    main(*sys.argv[1:])
