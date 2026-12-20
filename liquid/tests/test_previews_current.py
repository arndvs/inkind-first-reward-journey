"""liquid/previews/ is built from the blocks and fixtures by build_previews.py and committed.

A block or fixture change that isn't followed by a rebuild leaves the committed previews showing old
output. This test builds fresh previews into a temporary folder and compares them with the committed
copy, file by file. Screenshots are opt-in (they need a browser) and are not checked.
"""
import shutil

from build_previews import PREVIEWS, build


def stale_previews(fresh, committed):
    """Problems between a fresh build and the committed previews: missing, extra and differing files."""
    def files(folder):
        return {p.name: p for p in folder.iterdir() if p.is_file() and p.suffix in (".html", ".txt")}

    fresh_files, committed_files = files(fresh), files(committed)
    problems = [f"missing from previews/: {name}" for name in sorted(fresh_files.keys() - committed_files.keys())]
    problems += [f"not built any more: {name}" for name in sorted(committed_files.keys() - fresh_files.keys())]
    for name in sorted(fresh_files.keys() & committed_files.keys()):
        if fresh_files[name].read_bytes() != committed_files[name].read_bytes():
            problems.append(f"out of date: {name}")
    return problems


def test_committed_previews_match_a_fresh_build(tmp_path):
    build(out=tmp_path)
    problems = stale_previews(tmp_path, PREVIEWS)
    assert not problems, "Rebuild with python liquid/tests/build_previews.py:\n" + "\n".join(problems)


def test_the_check_catches_an_edited_preview(tmp_path):
    fresh, committed = tmp_path / "fresh", tmp_path / "committed"
    build(out=fresh)
    shutil.copytree(fresh, committed)
    (committed / "push-generic.txt").write_text("edited by hand\n")
    (committed / "email-generic.html").unlink()
    (committed / "email-retired-case.html").write_text("<p>old</p>")
    assert stale_previews(fresh, committed) == [
        "missing from previews/: email-generic.html",
        "not built any more: email-retired-case.html",
        "out of date: push-generic.txt",
    ]
