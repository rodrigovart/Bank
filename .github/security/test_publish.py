import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import publish


def finding(title, known_issue=None):
    return {
        "title": title, "owasp": "M6", "severity": "média", "location": "a.swift:1", "attacker": "a", "steps": ["a"],
        "impact": "a", "evidence": "a", "fix": "a", "done_when": "a", "sources": ["white box"], "known_issue": known_issue,
    }


class TextTests(unittest.TestCase):
    def test_hides_secrets(self):
        for secret in ["ghp_" + "a" * 36, "github_pat_" + "a" * 30, "sk-ant-" + "a" * 30, "AKIA" + "A" * 16]:
            self.assertEqual(publish.text(f"valor {secret} aqui"), "valor (segredo oculto) aqui")

    def test_breaks_mentions_references_and_links(self):
        for value in ["@nome", "a@exemplo.com", "#12", "GH-12", "gh-12", "https://x.com", "www.x.com", "WWW.x.com"]:
            result = publish.text(value)
            self.assertEqual(result.count("\u200b"), 1, value)
            self.assertEqual(result.replace("\u200b", ""), value)

    def test_escapes_html_and_markdown(self):
        self.assertEqual(publish.text("<img src=x>"), "&lt;img src=x>")
        self.assertEqual(publish.text("[a](b) | `c`"), r"\[a\](b) \| \`c\`")

    def test_joins_lines(self):
        self.assertEqual(publish.text("um\n## dois"), "um ## dois")


class IssueTests(unittest.TestCase):
    """Uma lista em memória faz o papel das issues do repositório."""

    def setUp(self):
        self.issues = []
        self.fail_at = None

    def api(self, path, *args, body=None):
        if "--slurp" in args:
            return [list(self.issues)]
        if "PATCH" in args:
            issue = next(i for i in self.issues if i["number"] == int(path.split("/")[1]))
            issue.update(body)
            return issue
        if len(self.issues) == self.fail_at:
            raise RuntimeError("sem rede")
        issue = {"number": len(self.issues) + 1, "state": "open", "user": {"login": "github-actions[bot]"}, **body}
        self.issues.append(issue)
        return issue

    def publish(self, findings):
        triage = {"summary": "a", "top10": [], "findings": findings, "discarded": []}
        with tempfile.TemporaryDirectory() as folder, \
                mock.patch.dict(os.environ, {"RUN_URL": "https://exemplo"}), \
                mock.patch.object(publish, "api", self.api):
            os.environ.pop("PR", None)
            os.environ.pop("GITHUB_STEP_SUMMARY", None)
            path = Path(folder, "triage.json")
            path.write_text(json.dumps(triage))
            publish.main(path)

    def titles(self):
        return [issue["title"] for issue in self.issues]

    def test_running_again_after_a_failure_does_not_duplicate(self):
        findings = [finding("Um"), finding("Dois"), finding("Três")]
        self.fail_at = 2
        with self.assertRaises(RuntimeError):
            self.publish(findings)
        self.fail_at = None
        self.publish(findings)
        self.assertEqual(self.titles(), ["Um", "Dois", "Três", "Auditoria de segurança: OWASP Mobile Top 10"])

    def test_closed_issue_does_not_come_back(self):
        self.publish([finding("Um")])
        self.issues[0]["state"] = "closed"
        self.publish([finding("um")])
        self.assertEqual(len(self.issues), 2)

    def test_every_issue_has_a_type(self):
        self.publish([finding("Um")])
        self.assertEqual([issue.get("type") for issue in self.issues], ["Bug", "Task"])

    def test_opens_at_most_five(self):
        self.publish([finding(str(number)) for number in range(8)])
        self.assertEqual(len(self.issues), publish.LIMIT + 1)


class CommentTests(unittest.TestCase):
    """Em um PR, a auditoria mantém um comentário só e não abre issues."""

    def test_updates_the_same_comment(self):
        comments = []

        def api(path, *args, body=None):
            if "--slurp" in args:
                return [list(comments)]
            if "PATCH" in args:
                self.assertEqual(path, "issues/comments/70")
                comments[0].update(body)
                return comments[0]
            self.assertEqual(path, "issues/3/comments")
            comments.append({"id": 70 + len(comments), "user": {"login": "github-actions[bot]"}, **body})
            return comments[-1]

        for title in ["Primeira", "Segunda"]:
            triage = {"summary": "a", "top10": [], "findings": [finding(title)], "discarded": []}
            with tempfile.TemporaryDirectory() as folder, \
                    mock.patch.dict(os.environ, {"RUN_URL": "https://exemplo", "PR": "3"}), \
                    mock.patch.object(publish, "api", api):
                os.environ.pop("GITHUB_STEP_SUMMARY", None)
                path = Path(folder, "triage.json")
                path.write_text(json.dumps(triage))
                publish.main(path)

        self.assertEqual(len(comments), 1)
        self.assertIn("Segunda", comments[0]["body"])
        self.assertNotIn("Primeira", comments[0]["body"])


if __name__ == "__main__":
    unittest.main()
