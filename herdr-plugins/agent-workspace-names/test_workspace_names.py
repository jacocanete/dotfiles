import os
import subprocess
import tempfile
import unittest
from unittest import mock

import workspace_names as wn


class TitleCase(unittest.TestCase):
    def test_cases(self):
        for raw, want in {
            "Herdr plugin for auto-naming sessions": "Herdr Plugin for Auto-Naming Sessions",
            "fix API login in src/auth.py": "Fix API Login in src/auth.py",
            "what this is for": "What This Is For",
            "update .env and --save-dev for $home": "Update .env and --save-dev for $home",
            "don't break (old) iPhone builds": "Don't Break (Old) iPhone Builds",
        }.items():
            self.assertEqual(wn.title_case(raw), want)


class Reconcile(unittest.TestCase):
    def rename(self, label, cwd):
        calls = []

        def herdr(*args):
            if args[:2] == ("workspace", "rename"):
                calls.append(args[3])
            return {
                "workspaces": [{"workspace_id": "w1", "label": label}],
                "agents": [
                    {"workspace_id": "w1", "agent": "claude", "terminal_title_stripped": "Fix the login"}
                ],
                "panes": [{"workspace_id": "w1", "cwd": cwd}],
            }

        with tempfile.TemporaryDirectory() as state, mock.patch.dict(
            os.environ, {"HERDR_PLUGIN_STATE_DIR": state}
        ), mock.patch.object(wn, "herdr", herdr):
            wn.main()
        return calls

    def test_home_and_project_defaults_are_renamed(self):
        self.assertEqual(self.rename("~", os.path.expanduser("~")), ["Fix the Login"])
        self.assertEqual(self.rename("my-app", "/srv/my-app"), ["Fix the Login"])

    def test_failed_rename_keeps_state_of_the_others(self):
        labels = {"w1": "app", "w2": "app"}
        title = "Fix one"

        def herdr(*args):
            if args[:2] == ("workspace", "rename"):
                if args[2] == "w2":
                    raise subprocess.CalledProcessError(1, "herdr")
                labels[args[2]] = args[3]
            return {
                "workspaces": [{"workspace_id": w, "label": l} for w, l in labels.items()],
                "agents": [{"workspace_id": w, "terminal_title_stripped": title} for w in labels],
                "panes": [{"workspace_id": w, "cwd": "/srv/app"} for w in labels],
            }

        with tempfile.TemporaryDirectory() as state, mock.patch.dict(
            os.environ, {"HERDR_PLUGIN_STATE_DIR": state}
        ), mock.patch.object(wn, "herdr", herdr), mock.patch("sys.stderr"):
            wn.main()
            title = "Fix two"
            wn.main()
        self.assertEqual(labels, {"w1": "Fix Two", "w2": "app"})

    def test_manual_name_is_kept(self):
        self.assertEqual(self.rename("claude-setup", os.path.expanduser("~")), [])


if __name__ == "__main__":
    unittest.main()
