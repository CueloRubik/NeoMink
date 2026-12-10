#!/usr/bin/env python3
"""Build the NeoMink GitHub Pages site from docs and published releases."""

import argparse
from collections import Counter
from datetime import date
from html import escape
import json
from pathlib import Path
import re
from shutil import copyfile
from string import Template
from urllib.parse import quote, urlsplit

from markdown_it import MarkdownIt

ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = "https://github.com/CueloRubik/NeoMink"
DOCUMENTS = {
    "programming-guide": "Programming guide",
    "api-reference": "Mink API reference",
    "neomink-0.1.0": "Language and package profile",
    "linux-runtime-dependencies": "Linux dependency policy",
}
NAVIGATION = {
    "Home": "index.html",
    "Documentation": "docs/index.html",
    "Download": "download/index.html",
    "Version history": "history/index.html",
}
VERSION = re.compile(r"v?((?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*))")


def heading_id(label, seen):
    slug = re.sub(r"[^\w\- ]", "", label.lower()).replace(" ", "-") or "section"
    number = seen[slug]
    seen[slug] += 1
    return slug if number == 0 else f"{slug}-{number}"


def document_html(source):
    markdown = MarkdownIt("commonmark").enable("table")
    tokens = markdown.parse(source.read_text(encoding="utf-8"))
    seen = Counter()
    for index, token in enumerate(tokens):
        if token.type == "heading_open":
            label = "".join(child.content for child in tokens[index + 1].children)
            token.attrSet("id", heading_id(label, seen))
        for child in token.children or ():
            if child.type not in ("link_open", "image"):
                continue
            attr = "href" if child.type == "link_open" else "src"
            url = urlsplit(child.attrGet(attr))
            if url.scheme or url.netloc or not url.path:
                continue
            target = (source.parent / url.path).resolve()
            relative = target.relative_to(ROOT).as_posix()
            fragment = f"#{url.fragment}" if url.fragment else ""
            if relative == f"docs/{target.name}" and target.stem in DOCUMENTS:
                child.attrSet(attr, f"{target.stem}.html{fragment}")
            else:
                view = "raw" if attr == "src" else ("tree" if target.is_dir() else "blob")
                child.attrSet(attr, f"{REPOSITORY}/{view}/main/{quote(relative)}{fragment}")
    markdown.renderer.rules["table_open"] = lambda *args: '<div class="table-scroll"><table>\n'
    markdown.renderer.rules["table_close"] = lambda *args: "</table></div>\n"
    return markdown.renderer.render(tokens, markdown.options, {})


def release_records(releases):
    records = []
    for release in releases:
        tag = release["tag_name"]
        version = VERSION.fullmatch(tag)
        if not version or release["draft"] or release["prerelease"] or not release["published_at"]:
            continue
        number = version[1]
        uploaded = {asset["name"] for asset in release["assets"] if asset["state"] == "uploaded"}
        files = {
            "Linux x86-64 (.tar.gz)": f"NeoMink-{number}-linux-amd64.tar.gz",
            "SHA256SUMS": "SHA256SUMS",
            "Dependency inventory": "dependencies.json",
        }
        downloads = files if set(files.values()) <= uploaded else {}
        records.append((tuple(map(int, number.split("."))), tag, number,
                        date.fromisoformat(release["published_at"][:10]), downloads))
    return sorted(records, key=lambda item: (item[0], item[3]), reverse=True)


def release_html(record, featured=False):
    _, tag, number, published, files = record
    base = f"{REPOSITORY}/releases"
    links = []
    for index, (label, filename) in enumerate(files.items()):
        style = ' class="button"' if featured and index == 0 else ""
        links.append(f'<a{style} href="{base}/download/{tag}/{quote(filename)}">{label}</a>')
    links.append(f'<a href="{base}/tag/{tag}">GitHub release notes</a>')
    extra = " · Ubuntu 24.04 LTS" if files else ""
    legacy = ""
    if number == "1.0.0" and files:
        legacy = (
            '<p>On Ubuntu 24.04, the 1.0.0 package requires '
            '<code>libsndio7.0</code> and <code>libdecor-0-0</code>. Install them with '
            '<code>sudo apt install libsndio7.0 libdecor-0-0</code> if needed.</p>'
        )
    return (
        f'<article class="release"><h2>NeoMink {number}</h2>'
        f'<p class="release-meta"><time datetime="{published.isoformat()}">'
        f'{published.strftime("%B %d, %Y")}</time>{extra}</p>'
        f'<div class="release-links">{"".join(links)}</div>{legacy}</article>'
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="new output directory")
    parser.add_argument("--releases", type=Path, help="JSON array from GitHub’s releases API")
    args = parser.parse_args()
    releases = release_records(json.loads(args.releases.read_text()) if args.releases else [])
    output = args.output
    output.mkdir(parents=True)
    (output / "assets").mkdir()
    copyfile(ROOT / "site/site.css", output / "assets/site.css")
    copyfile(ROOT / "packaging/linux/neomink-app-008-128.png", output / "assets/neomink.png")
    layout = Template((ROOT / "site/layout.html").read_text())

    def page(path, title, section, content, description):
        prefix = "../" * (len(Path(path).parts) - 1)
        navigation = []
        for name, link in NAVIGATION.items():
            current = ' aria-current="page"' if name == section else ""
            navigation.append(f'<a href="{prefix}{link}"{current}>{name}</a>')
        destination = output / path
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(layout.substitute(
            title=escape(title), description=escape(description, quote=True),
            root=prefix, navigation="".join(navigation), content=content,
        ), encoding="utf-8")

    page("index.html", "NeoMink — Desktop SDK for Nim", "Home",
         (ROOT / "site/index.html").read_text(), "Create and distribute desktop applications in Nim.")
    doc_links = "".join(f'<a href="{slug}.html">{title}</a>' for slug, title in DOCUMENTS.items())
    page("docs/index.html", "Documentation — NeoMink", "Documentation", f"""
<section class="page prose">
  <p class="kicker">DEVELOPER DOCUMENTATION</p>
  <h1>Documentation</h1>
  <p class="intro">Create your first project, learn how the runtime works, and look up the Mink APIs.</p>
  <nav class="docs-links" aria-label="Documentation topics">{doc_links}</nav>
  <h2>Start a project</h2>
  <p>Install NeoMink, open a terminal, and let Mink create a desktop app.</p>
  <pre><code>mink new --app MyApp
mink check MyApp
mink run --trusted MyApp</code></pre>
  <p><a href="programming-guide.html">Continue to the programming guide</a></p>
  <p><a href="{REPOSITORY}/tree/main/examples">Browse example projects</a></p>
</section>
""", "Find the NeoMink programming guide, APIs, and runtime reference.")
    for slug, title in DOCUMENTS.items():
        body = document_html(ROOT / f"docs/{slug}.md")
        page(f"docs/{slug}.html", f"{title} — NeoMink", "Documentation",
             f'<article class="page prose"><nav class="docs-links" aria-label="Documentation topics">'
             f'<a href="index.html">Documentation home</a>{doc_links}</nav>{body}</article>', title)

    latest = next((record for record in releases if record[4]), None)
    download = release_html(latest, featured=True) if latest else """
<p>No verified stable Linux download is listed yet. Check the
<a href="https://github.com/CueloRubik/NeoMink/releases">GitHub releases</a> for publication status.</p>
"""
    steps = """
<h2>Installation</h2>
<p>Download the archive, SHA256SUMS and the dependency inventory from the same release.
Open a terminal in the download folder, then verify and install the package.</p>
<pre><code>sha256sum --check SHA256SUMS
tar -xzf ARCHIVE.tar.gz
./NeoMink/Install-NeoMink
mink --version</code></pre>
<p>Replace <code>ARCHIVE.tar.gz</code> with the downloaded filename.
See the <a href="../docs/index.html">documentation</a> to create a project.</p>
"""
    page("download/index.html", "Download — NeoMink", "Download", f"""
<section class="page prose">
  <h1>Download NeoMink</h1>
  <p class="intro">Install the NeoMink app and the <code>mink</code> command on Ubuntu 24.04 LTS, x86-64.</p>
  {download}
  {steps if latest else ""}
  <p><a href="../history/index.html">Browse the version history</a></p>
</section>
""", "Download the latest stable Linux release of NeoMink.")
    history = "".join(release_html(record) for record in releases)
    if not history:
        history = '<p>No stable releases are listed yet.</p>'
    page("history/index.html", "Version history — NeoMink", "Version history", f"""
<section class="page">
  <h1>Version history</h1>
  <p class="intro">Official stable releases, including earlier downloads and their release notes.</p>
  {history}
</section>
""", "Find older stable versions, downloads and release notes for NeoMink.")


if __name__ == "__main__":
    main()
