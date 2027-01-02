# Tiny Hexer - help index builder
# Copyright (C) 2001-2027 Markus Stephany
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.

"""Builds help/data/nav.js: contents, keyword index and search index of the help.

Run it after changing a help page, help/data/contents.txt or
help/data/keywords.txt:

    python -I tools/helpbuild.py

contents.txt: one entry per line, two spaces per level, "title | page#anchor"
(an entry without " | " is a heading without page). keywords.txt: one
"keyword | page#anchor" per line. topics.txt: one "topic | page" per line, the
program reads it. Lines starting with # are comments.

The search index has one entry per section of a page (from one heading to the
next), with the anchor of the heading, so a hit leads to the right place.

Dead links, pictures, contents entries, keywords and topics, and pages missing in
the contents, are listed and make the exit code 1.
"""
import glob
import html
import json
import os
import posixpath
import re
import sys

HELP = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'help')


def read_lines(name):
    with open(os.path.join(HELP, 'data', name), encoding='utf-8') as f:
        for line in f:
            line = line.rstrip('\r\n')
            if line.strip() and not line.lstrip().startswith('#'):
                yield line


def split_entry(line):
    if ' | ' in line:
        title, href = line.rsplit(' | ', 1)
        return title.strip(), href.strip()
    return line.strip(), ''


def load_contents():
    root = []
    stack = [(-1, root)]
    for line in read_lines('contents.txt'):
        depth = (len(line) - len(line.lstrip(' '))) // 2
        title, href = split_entry(line)
        node = [title, href, []]
        while stack[-1][0] >= depth:
            stack.pop()
        stack[-1][1].append(node)
        stack.append((depth, node[2]))
    return root


def load_keywords():
    return [list(split_entry(line)) for line in read_lines('keywords.txt')]


def text_of(fragment):
    fragment = re.sub(r'(?is)<(script|style)\b.*?</\1>', ' ', fragment)
    fragment = re.sub(r'(?s)<!--.*?-->', ' ', fragment)
    fragment = re.sub(r'<[^>]+>', ' ', fragment)
    return re.sub(r'\s+', ' ', html.unescape(fragment)).strip()


# headings and the blocks of the script reference (one per command or function)
HEADING = re.compile(r'(?is)<(h[1-4])\b[^>]*>(.*?)</\1>'
                     r'|<(div)\b[^>]*class="scriptcmd(?:np)?"[^>]*>(.*?)</div>')
ANCHOR = re.compile(r'(?i)<a\b[^>]*\b(?:name|id)="([^"]+)"')


def sections(page):
    with open(os.path.join(HELP, page), encoding='utf-8') as f:
        s = f.read()
    m = re.search(r'(?is)<main\b[^>]*>(.*)</main>', s)
    body = m.group(1) if m else s
    t = re.search(r'(?is)<title>(.*?)</title>', s)
    page_title = text_of(t.group(1)).rstrip(' *') if t else page
    heads = list(HEADING.finditer(body))
    result = []
    if not heads:
        result.append([page, page_title, page_title, text_of(body)])
        return result
    start_text = text_of(body[:heads[0].start()])
    for i, h in enumerate(heads):
        end = heads[i + 1].start() if i + 1 < len(heads) else len(body)
        # the anchor right before or inside the heading
        before = body[max(0, h.start() - 200):h.start()]
        a = ANCHOR.findall(h.group(0)) or ANCHOR.findall(before[-120:])
        href = page if i == 0 or not a else page + '#' + a[-1]
        text = text_of(body[h.end():end])
        if i == 0 and start_text:
            text = start_text + ' ' + text
        title = text_of(h.group(2) if h.group(1) else h.group(4)).rstrip(' *')
        result.append([href, page_title, title, text])
    return result


# what a page offers as a target, and what it refers to
TARGET = re.compile(r'(?i)\b(?:name|id)\s*=\s*"([^"]+)"')
REFERENCE = re.compile(r'(?i)\b(?:href|src)\s*=\s*"([^"]*)"')


def hrefs_of(nodes):
    for title, href, children in nodes:
        if href:
            yield title, href
        yield from hrefs_of(children)


def dead_links(pages, contents, keywords):
    """All links, pictures, contents and keywords without a target, and pages
    missing in the contents (those of messages/: in the topics)."""
    source = {}
    for p in pages:
        with open(os.path.join(HELP, p), encoding='utf-8') as f:
            source[p] = re.sub(r'(?s)<!--.*?-->', '', f.read())
    targets = {p: set(TARGET.findall(s)) for p, s in source.items()}
    # the names as they are on the disk: Windows would accept any case
    files = {os.path.relpath(os.path.join(d, n), HELP).replace('\\', '/')
             for d, _, names in os.walk(HELP) for n in names}

    def alive(page, href):
        name, _, anchor = href.partition('#')
        target = posixpath.normpath(posixpath.join(posixpath.dirname(page), name)) if name else page
        if target not in files:
            return False
        return not anchor or target not in targets or html.unescape(anchor) in targets[target]

    bad = []
    for p, s in source.items():
        for href in REFERENCE.findall(s):
            if not re.match(r'(?i)[a-z][a-z0-9+.-]*:', href) and not alive(p, href):
                bad.append(f'{p}: {href}')
    listed = set()
    for title, href in hrefs_of(contents):
        listed.add(href.split('#')[0])
        if not alive('', href):
            bad.append(f'contents.txt, {title}: {href}')
    for title, href in keywords:
        if not alive('', href):
            bad.append(f'keywords.txt, {title}: {href}')
    opened = set()
    for line in read_lines('topics.txt'):
        topic, href = split_entry(line)
        opened.add(href)
        # the program opens files, it knows no anchors
        if href not in files:
            bad.append(f'topics.txt, {topic}: {href}')
    for p in pages:
        if p.startswith('messages/'):
            if p not in opened:
                bad.append(f'not in topics.txt: {p}')
        elif p not in listed:
            bad.append(f'not in contents.txt: {p}')
    return bad


def main():
    pages = sorted(p.replace('\\', '/') for p in
                   glob.glob('*.html', root_dir=HELP) + glob.glob('messages/*.html', root_dir=HELP))
    docs = []
    for p in pages:
        docs.extend(sections(p))
    data = {'contents': load_contents(), 'keywords': load_keywords(), 'docs': docs}
    out = os.path.join(HELP, 'data', 'nav.js')
    with open(out, 'w', encoding='utf-8', newline='\n') as f:
        f.write('// Tiny Hexer - contents, keyword index and search index of the help\n'
                '// Copyright (C) 2001-2027 Markus Stephany\n'
                '//\n'
                '// This Source Code Form is subject to the terms of the Mozilla Public\n'
                '// License, v. 2.0. If a copy of the MPL was not distributed with this\n'
                '// file, You can obtain one at https://mozilla.org/MPL/2.0/.\n'
                '//\n'
                '// generated by tools/helpbuild.py, do not edit\n')
        # one entry per line: who searches the folder for a word gets the
        # section with it, not the text of the whole help
        f.write('var HELP_NAV = {\n')
        f.write(',\n'.join(
            f'"{key}":[\n' + ',\n'.join(json.dumps(e, ensure_ascii=False, separators=(',', ':')) for e in entries) + '\n]'
            for key, entries in data.items()))
        f.write('\n};\n')
    bad = dead_links(pages, data['contents'], data['keywords'])
    print(f'{len(pages)} pages, {len(docs)} sections, {len(data["keywords"])} keywords, '
          f'{os.path.getsize(out) // 1024} KiB')
    for line in bad:
        print('dead:', line, file=sys.stderr)
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
