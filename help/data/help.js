// Tiny Hexer - header, contents, keyword index and search of the help
// Copyright (C) 2001-2027 Markus Stephany
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

// help of Tiny Hexer: header, contents, keyword index and search.
// the data (HELP_NAV) comes from data/nav.js, built by tools/helpbuild.py.
// works with file:// pages, without a server.
// "more..." / "less..." of the script reference: <name>0 holds the "more" link,
// <name>1 the "less" link, <name>2 the details
function More(name) {
  var d = document.getElementById(name + '2');
  if (!d) return;
  d.style.display = 'block';
  document.getElementById(name + '1').style.display = 'block';
  var m = document.getElementById(name + '0');
  if (m) m.style.display = 'none';
}

function Collapse(name) {
  var m = document.getElementById(name + '0');
  if (m) m.style.display = 'block';
  var l = document.getElementById(name + '1');
  if (l) l.style.display = 'none';
  var d = document.getElementById(name + '2');
  if (d) d.style.display = 'none';
}

(function () {
  'use strict';
  var nav = window.HELP_NAV;
  var main = document.getElementById('content');
  if (!nav || !main) return;

  // path from this page to the help folder ("" or "../")
  var script = document.querySelector('script[src$="data/help.js"]');
  var base = script ? script.getAttribute('src').replace(/data\/help\.js$/, '') : '';
  var here = location.pathname.replace(/\\/g, '/');
  var page = here.substring(here.lastIndexOf('/') + 1).toLowerCase();
  if (base === '../') page = 'messages/' + page;
  var hash = location.hash;

  function el(tag, attrs, text) {
    var e = document.createElement(tag);
    if (attrs) for (var k in attrs) e.setAttribute(k, attrs[k]);
    if (text !== undefined) e.textContent = text;
    return e;
  }

  function fileOf(href) { return href.split('#')[0].toLowerCase(); }

  // ---- header and layout ----

  var top = el('header', { 'class': 'top' });
  var menu = el('button', { 'class': 'menu', title: 'Contents' }, '\u2630');
  var brand = el('a', { 'class': 'brand', href: base + 'index.html' }, 'Tiny Hexer');
  brand.appendChild(el('span', null, 'Help'));
  var searchBox = el('div', { 'class': 'search' });
  var search = el('input', { type: 'search', placeholder: 'Search the help  ( / )', 'aria-label': 'Search' });
  searchBox.appendChild(search);
  top.appendChild(menu);
  top.appendChild(brand);
  top.appendChild(searchBox);

  var layout = el('div', { 'class': 'layout' });
  var side = el('aside', { 'class': 'side' });
  var tabs = el('div', { 'class': 'tabs' });
  var tabContents = el('button', { 'class': 'on' }, 'Contents');
  var tabIndex = el('button', null, 'Index');
  tabs.appendChild(tabContents);
  tabs.appendChild(tabIndex);
  var paneContents = el('div', { 'class': 'pane' });
  var paneIndex = el('div', { 'class': 'pane', hidden: '' });
  side.appendChild(tabs);
  side.appendChild(paneContents);
  side.appendChild(paneIndex);

  document.body.insertBefore(top, document.body.firstChild);
  main.parentNode.insertBefore(layout, main);
  layout.appendChild(side);
  layout.appendChild(main);

  menu.addEventListener('click', function () { side.classList.toggle('open'); });

  function showTab(index) {
    tabContents.classList.toggle('on', !index);
    tabIndex.classList.toggle('on', index);
    paneContents.hidden = index;
    paneIndex.hidden = !index;
    if (index && !paneIndex.firstChild) buildIndex();
    if (index) indexFilter.focus();
  }
  tabContents.addEventListener('click', function () { showTab(false); });
  tabIndex.addEventListener('click', function () { showTab(true); });

  // ---- contents ----

  var current = null;

  function buildTree(nodes, parent) {
    var ul = el('ul');
    var open = false;
    nodes.forEach(function (n) {
      var li = el('li');
      var item = el('div', { 'class': 'item' });
      var toggle = el('button', { 'class': 'toggle' + (n[2].length ? '' : ' leaf'), tabindex: '-1' }, '\u25B8');
      item.appendChild(toggle);
      var link;
      if (n[1]) {
        link = el('a', { href: base + n[1] }, n[0]);
        var f = fileOf(n[1]);
        if (f === page && (!current || ('#' + (n[1].split('#')[1] || '')) === hash)) {
          if (current) current.classList.remove('current');
          current = link;
          link.classList.add('current');
          open = true;
        }
      } else {
        link = el('span', { 'class': 'head' }, n[0]);
      }
      item.appendChild(link);
      li.appendChild(item);
      if (n[2].length) {
        var sub = buildTree(n[2], li);
        li.appendChild(sub.ul);
        if (sub.open) open = true;
        if (!sub.open && !(n[1] && fileOf(n[1]) === page)) li.classList.add('closed');
        toggle.textContent = li.classList.contains('closed') ? '\u25B8' : '\u25BE';
        toggle.addEventListener('click', function () {
          li.classList.toggle('closed');
          toggle.textContent = li.classList.contains('closed') ? '\u25B8' : '\u25BE';
        });
        if (!n[1]) link.addEventListener('click', function () { toggle.click(); });
      }
      ul.appendChild(li);
    });
    return { ul: ul, open: open };
  }

  paneContents.appendChild(buildTree(nav.contents).ul);
  if (current) setTimeout(function () { current.scrollIntoView({ block: 'center' }); }, 0);

  // ---- keyword index ----

  var indexFilter = el('input', { type: 'search', placeholder: 'Type a keyword', 'aria-label': 'Keyword' });
  var indexList = el('div', { 'class': 'kw' });

  function pageTitle(href) {
    var f = fileOf(href);
    for (var i = 0; i < nav.docs.length; i++)
      if (fileOf(nav.docs[i][0]) === f) return nav.docs[i][1];
    return href;
  }

  function buildIndex() {
    paneIndex.appendChild(indexFilter);
    paneIndex.appendChild(indexList);
    var groups = [];
    nav.keywords.forEach(function (k) {
      var g = groups.length && groups[groups.length - 1];
      if (g && g.name === k[0]) g.targets.push(k[1]);
      else groups.push({ name: k[0], targets: [k[1]] });
    });
    groups.forEach(function (g) {
      var div = el('div');
      div.dataset.key = g.name.toLowerCase();
      if (g.targets.length === 1) {
        div.appendChild(el('a', { href: base + g.targets[0] }, g.name));
      } else {
        div.appendChild(el('a', { href: base + g.targets[0] }, g.name));
        g.targets.forEach(function (t) {
          div.appendChild(el('a', { 'class': 'sub', href: base + t }, pageTitle(t)));
        });
      }
      indexList.appendChild(div);
    });
    indexFilter.addEventListener('input', function () {
      var q = indexFilter.value.trim().toLowerCase();
      var first = null;
      Array.prototype.forEach.call(indexList.children, function (d) {
        var show = !q || d.dataset.key.indexOf(q) > -1;
        d.hidden = !show;
        if (show && !first && d.dataset.key.indexOf(q) === 0) first = d;
      });
      if (first) first.scrollIntoView({ block: 'nearest' });
    });
    indexFilter.addEventListener('keydown', function (e) {
      if (e.key !== 'Enter') return;
      var d = Array.prototype.find.call(indexList.children, function (x) { return !x.hidden; });
      if (d) location.href = d.querySelector('a').href;
    });
  }

  // ---- search ----

  var original = null;   // content of the page while results are shown

  function terms(q) {
    return q.toLowerCase().split(/\s+/).filter(function (t) { return t.length > 0; });
  }

  function count(hay, t) {
    var n = 0, i = hay.indexOf(t);
    while (i > -1) { n++; i = hay.indexOf(t, i + t.length); }
    return n;
  }

  function escapeRe(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); }

  function snippet(text, ts) {
    var low = text.toLowerCase(), at = -1;
    for (var i = 0; i < ts.length && at < 0; i++) at = low.indexOf(ts[i]);
    var from = Math.max(0, at - 80);
    var s = (from > 0 ? '\u2026 ' : '') + text.substr(from, 240) + (from + 240 < text.length ? ' \u2026' : '');
    return s;
  }

  function addMarked(parent, text, ts) {
    var re = new RegExp('(' + ts.map(escapeRe).join('|') + ')', 'ig');
    var last = 0, m;
    while ((m = re.exec(text))) {
      parent.appendChild(document.createTextNode(text.substring(last, m.index)));
      parent.appendChild(el('mark', null, m[0]));
      last = m.index + m[0].length;
    }
    parent.appendChild(document.createTextNode(text.substring(last)));
  }

  function linkWithHighlight(href, ts) {
    var p = href.split('#');
    return base + p[0] + '?hl=' + encodeURIComponent(ts.join(' ')) + (p[1] ? '#' + p[1] : '');
  }

  function runSearch(q) {
    var ts = terms(q);
    if (!ts.length) { closeSearch(); return; }
    var hits = [];
    nav.docs.forEach(function (d) {
      var title = (d[2] + ' ' + d[1]).toLowerCase(), text = d[3].toLowerCase(), score = 0;
      for (var i = 0; i < ts.length; i++) {
        var inTitle = count(title, ts[i]), inText = count(text, ts[i]);
        if (!inTitle && !inText) return;
        score += inTitle * 20 + Math.min(inText, 20);
      }
      hits.push({ d: d, score: score });
    });
    hits.sort(function (a, b) { return b.score - a.score; });
    if (original === null) original = Array.prototype.slice.call(main.childNodes);
    main.textContent = '';
    var box = el('div', { 'class': 'results' });
    box.appendChild(el('h1', null, 'Search'));
    box.appendChild(el('div', { 'class': 'count' },
      hits.length ? hits.length + (hits.length === 1 ? ' section found' : ' sections found') +
      (hits.length > 60 ? ', the first 60 are shown' : '') : 'Nothing found for \u201C' + q + '\u201D.'));
    hits.slice(0, 60).forEach(function (h) {
      var div = el('div', { 'class': 'hit' });
      var a = el('a', { 'class': 'title', href: linkWithHighlight(h.d[0], ts) });
      addMarked(a, h.d[2], ts);
      div.appendChild(a);
      if (h.d[2] !== h.d[1]) div.appendChild(el('span', { 'class': 'page' }, h.d[1]));
      var sn = el('div', { 'class': 'snip' });
      addMarked(sn, snippet(h.d[3], ts), ts);
      div.appendChild(sn);
      box.appendChild(div);
    });
    main.appendChild(box);
    window.scrollTo(0, 0);
  }

  function closeSearch() {
    if (original === null) return;
    main.textContent = '';
    original.forEach(function (n) { main.appendChild(n); });
    original = null;
  }

  var timer = 0;
  search.addEventListener('input', function () {
    clearTimeout(timer);
    var q = search.value;
    timer = setTimeout(function () { if (q.trim().length >= 2 || !q.trim()) runSearch(q); }, 200);
  });
  search.addEventListener('keydown', function (e) {
    if (e.key === 'Enter') { clearTimeout(timer); runSearch(search.value); }
    if (e.key === 'Escape') { search.value = ''; closeSearch(); }
  });
  document.addEventListener('keydown', function (e) {
    var t = e.target.tagName;
    if (e.key === '/' && t !== 'INPUT' && t !== 'TEXTAREA') { e.preventDefault(); search.focus(); search.select(); }
  });

  // ---- highlight the words of a search on the target page ----

  var hl = /[?&]hl=([^&#]*)/.exec(location.search);
  if (hl) {
    var ts = terms(decodeURIComponent(hl[1].replace(/\+/g, ' ')));
    if (ts.length) {
      var re = new RegExp('(' + ts.map(escapeRe).join('|') + ')', 'ig');
      var walker = document.createTreeWalker(main, NodeFilter.SHOW_TEXT, null);
      var nodes = [], n;
      while ((n = walker.nextNode())) if (re.test(n.nodeValue)) nodes.push(n);
      var first = null;
      nodes.forEach(function (t) {
        var frag = document.createDocumentFragment();
        addMarked(frag, t.nodeValue, ts);
        if (!first) first = frag.querySelector('mark');
        t.parentNode.replaceChild(frag, t);
      });
      search.value = ts.join(' ');
    }
  }

  // ---- open the details of an anchor ("page.html#call") and of search hits ----

  function openFor(node) {
    for (var e = node; e && e !== main; e = e.parentNode)
      if (e.id && /2$/.test(e.id) && e.classList && e.classList.contains('displaynone'))
        More(e.id.slice(0, -1));
  }

  function openHash() {
    if (!location.hash) return;
    var name = decodeURIComponent(location.hash.slice(1));
    if (document.getElementById(name + '2')) More(name);
  }
  openHash();
  window.addEventListener('hashchange', openHash);
  Array.prototype.forEach.call(main.querySelectorAll('mark'), openFor);
  if (hl && !hash) {
    var m1 = main.querySelector('mark');
    if (m1) m1.scrollIntoView({ block: 'center' });
  }

  // ---- footer ----

  var footer = el('footer', { 'class': 'bottom' }, 'Tiny Hexer \u00B7 \u00A9 2001-2027 Markus Stephany \u00B7 ');
  footer.appendChild(el('a', { href: base + 'license.html' }, 'Mozilla Public License 2.0'));
  document.body.appendChild(footer);

  // ---- back to the top ----

  var totop = el('button', { 'class': 'totop', title: 'Back to the top' }, '\u2191');
  document.body.appendChild(totop);
  totop.addEventListener('click', function () { window.scrollTo({ top: 0, behavior: 'smooth' }); });
  window.addEventListener('scroll', function () { totop.classList.toggle('show', window.scrollY > 400); });
})();
