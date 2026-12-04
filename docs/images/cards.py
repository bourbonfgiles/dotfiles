"""Card diagrams for the docs, as SVGs that follow GitHub's light and dark theme.

Run from anywhere: python3 docs/images/cards.py
Every diagram is defined at the bottom of this file; edit the text there and
rerun. It warns when text is likely too long for its card.
"""
import pathlib
from html import escape as e

OUT = pathlib.Path(__file__).parent
W = 900
SANS = '-apple-system, "Segoe UI", "Noto Sans", Helvetica, Arial, sans-serif'
MONO = 'ui-monospace, "SF Mono", Menlo, Consolas, "Liberation Mono", monospace'
STYLE = f"""  <style>
    .frame {{ fill: none; stroke: #d0d7de; }}
    .card {{ fill: #f6f8fa; stroke: #d0d7de; }}
    .done {{ fill: #dafbe1; stroke: #aceebb; }}
    .warn {{ fill: #fff8c5; stroke: #eac54f; }}
    .chip {{ fill: none; stroke: #d0d7de; }}
    .pick {{ fill: #0969da; stroke: #0969da; }}
    .head {{ fill: #1f2328; font: 600 17px {SANS}; }}
    .title {{ fill: #1f2328; font: 600 18px {SANS}; }}
    .ctrl {{ fill: #0969da; font: 13px {MONO}; }}
    .desc {{ fill: #59636e; font: 14px {SANS}; }}
    .chipt {{ fill: #59636e; font: 14px {MONO}; }}
    .pickt {{ fill: #ffffff; font: 600 14px {MONO}; }}
    .arrow {{ stroke: #59636e; stroke-width: 1.5; fill: none; }}
    .tip {{ fill: #59636e; }}
    .c {{ text-anchor: middle; }}
    @media (prefers-color-scheme: dark) {{
      .frame {{ stroke: #3d444d; }}
      .card {{ fill: #151b23; stroke: #3d444d; }}
      .done {{ fill: #12261e; stroke: #1f4a33; }}
      .warn {{ fill: #272115; stroke: #4d3f1a; }}
      .chip {{ stroke: #3d444d; }}
      .pick {{ fill: #1f6feb; stroke: #1f6feb; }}
      .head, .title {{ fill: #f0f6fc; }}
      .ctrl {{ fill: #4493f8; }}
      .desc, .chipt {{ fill: #9198a1; }}
      .arrow {{ stroke: #9198a1; }}
      .tip {{ fill: #9198a1; }}
    }}
  </style>
"""
# Rough average glyph widths, for overflow warnings
PX = {'title': 10.0, 'desc': 7.1, 'ctrl': 7.9, 'chipt': 8.5}
current = ''


def fits(text, cls, room):
    if len(text) * PX[cls] > room:
        print(f'  warning: {current}: "{text}" may not fit ({cls}, {room:.0f}px)')


def svg(name, title, h, body):
    global current
    doc = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {h}" width="{W}" height="{h}" role="img" aria-labelledby="t">\n'
           f'  <title id="t">{e(title)}</title>\n{STYLE}\n'
           f'  <rect class="frame" x="1" y="1" width="{W-2}" height="{h-2}" rx="14"/>\n'
           f'  <text class="head" x="24" y="36">{e(title)}</text>\n{body}</svg>\n')
    (OUT / f'{name}.svg').write_text(doc)
    print(f'{name}.svg')


def tip(x, y):
    return f'  <path class="tip" d="M{x-6} {y} L{x+6} {y} L{x} {y+8} Z"/>\n'


def flow(name, title, steps):
    """Cards top to bottom. A step is (title, mono, description, class), or a
    list of those to sit side by side. A single step after a row may add a
    fifth item: the indexes of the row's cards that arrow into it."""
    global current
    current = name
    ch, gap, y, out = 84, 40, 60, []
    rows = [s if isinstance(s, list) else [s] for s in steps]
    prev = None
    for row in rows:
        n = len(row)
        cw = (W - 48 - 16 * (n - 1)) / n
        cx = [24 + i * (cw + 16) + cw / 2 for i in range(n)]
        if prev:
            a = y - gap
            pcx, pn = prev
            if pn == 1 and n == 1:
                out.append(f'  <path class="arrow" d="M{cx[0]} {a+8} V{a+26}"/>\n' + tip(cx[0], a + 26))
            elif pn == 1:
                out.append(f'  <path class="arrow" d="M{pcx[0]} {a+8} V{a+16} M{cx[0]} {a+16} H{cx[-1]}"/>\n')
                for x in cx:
                    out.append(f'  <path class="arrow" d="M{x} {a+16} V{a+26}"/>\n' + tip(x, a + 26))
            else:
                src = row[0][4] if n == 1 and len(row[0]) > 4 else range(pn)
                xs = [pcx[i] for i in src]
                for x in xs:
                    out.append(f'  <path class="arrow" d="M{x} {a+8} V{a+16}"/>\n')
                to = cx[0] if n == 1 else None
                if to is not None:
                    lo, hi = min(xs + [to]), max(xs + [to])
                    out.append(f'  <path class="arrow" d="M{lo} {a+16} H{hi} M{to} {a+16} V{a+26}"/>\n' + tip(to, a + 26))
        for i, card in enumerate(row):
            t, m, d, cls = card[:4]
            x = 24 + i * (cw + 16)
            for text, k in ((t, 'title'), (m, 'ctrl'), (d, 'desc')):
                fits(text, k, cw - 32)
            out.append(f'  <rect class="{cls}" x="{x}" y="{y}" width="{cw}" height="{ch}" rx="10"/>\n'
                       f'  <text class="title c" x="{cx[i]}" y="{y+28}">{e(t)}</text>\n'
                       f'  <text class="ctrl c" x="{cx[i]}" y="{y+50}">{e(m)}</text>\n'
                       f'  <text class="desc c" x="{cx[i]}" y="{y+70}">{e(d)}</text>\n')
        prev = (cx, n)
        y += ch + gap
    svg(name, title, y - gap + 24, ''.join(out))


def pills(items, x0, y, right, cls='chip', tcls='chipt'):
    """Wrapping pills from x0; returns (svg, bottom y)."""
    out, x = [], x0
    for t in items:
        w = 24 + PX['chipt'] * len(t)
        if x + w > right:
            x, y = x0, y + 44
        out.append(f'  <rect class="{cls}" x="{x}" y="{y}" width="{w}" height="34" rx="17"/>\n'
                   f'  <text class="{tcls} c" x="{x+w/2}" y="{y+22}">{e(t)}</text>\n')
        x += w + 10
    return ''.join(out), y + 34


def checklist(name, title, rows, tools_title='', tools=()):
    """rows: (need, detail, badge)"""
    global current
    current = name
    rh, gap, y, out = 72, 12, 60, []
    for need, d, badge in rows:
        bw = max(120, 28 + PX['ctrl'] * len(badge))
        fits(need, 'title', W - 48 - bw - 60)
        fits(d, 'desc', W - 48 - bw - 60)
        out.append(f'  <rect class="card" x="24" y="{y}" width="{W-48}" height="{rh}" rx="10"/>\n'
                   f'  <text class="title" x="44" y="{y+31}" style="font-size:17px">{e(need)}</text>\n'
                   f'  <text class="desc" x="44" y="{y+53}">{e(d)}</text>\n'
                   f'  <rect class="chip" x="{W-44-bw}" y="{y+18}" width="{bw}" height="36" rx="18"/>\n'
                   f'  <text class="ctrl c" x="{W-44-bw/2}" y="{y+41}" style="font-size:14px">{e(badge)}</text>\n')
        y += rh + gap
    if tools:
        y += 14
        out.append(f'  <text class="head" x="24" y="{y+10}">{e(tools_title)}</text>\n')
        p, y = pills(tools, 24, y + 28, W - 24)
        out.append(p)
        y += 24
    else:
        y += 24 - gap
    svg(name, title, y, ''.join(out))


def bands(name, title, rows):
    """Stacked cards, each with a title, a line, and wrapping pills.
    rows: (title, description, pills, class)"""
    global current
    current = name
    gap, y, out = 12, 60, []
    for t, d, items, cls in rows:
        fits(t, 'title', W - 88)
        fits(d, 'desc', W - 88)
        p, bottom = pills(items, 44, y + 66, W - 44)
        h = bottom - y + 18
        out.append(f'  <rect class="{cls}" x="24" y="{y}" width="{W-48}" height="{h}" rx="10"/>\n'
                   f'  <text class="title" x="44" y="{y+30}">{e(t)}</text>\n'
                   f'  <text class="desc" x="44" y="{y+52}">{e(d)}</text>\n' + p)
        y += h + gap
    svg(name, title, y - gap + 24, ''.join(out))


def grid(name, title, tags, rows):
    """One row per option, a pill per tag, the chosen one filled.
    rows: (option, description, chosen tag)"""
    global current
    current = name
    rh, gap, y, out = 72, 12, 60, []
    cw = 150
    cx0 = W - 44 - 3 * cw - 2 * 16
    for p, d, pick in rows:
        out.append(f'  <rect class="card" x="24" y="{y}" width="{W-48}" height="{rh}" rx="10"/>\n'
                   f'  <text class="ctrl" x="44" y="{y+30}" style="font-size:15px">{e(p)}</text>\n'
                   f'  <text class="desc" x="44" y="{y+52}">{e(d)}</text>\n')
        for i, t in enumerate(tags):
            x = cx0 + i * (cw + 16)
            on = t == pick
            out.append(f'  <rect class="{"pick" if on else "chip"}" x="{x}" y="{y+18}" width="{cw}" height="36" rx="18"/>\n'
                       f'  <text class="{"pickt" if on else "chipt"} c" x="{x+cw/2}" y="{y+41}">{e(t)}</text>\n')
        y += rh + gap
    svg(name, title, y - gap + 24, ''.join(out))


# ── Diagrams ──────────────────────────────────────────────────────────────

C, D, X = 'card', 'done', 'warn'

bands('model', 'What manages what', [
    ('chezmoi', 'Home files, from home/ via .chezmoiroot', ['~/.zshrc', '~/.gitconfig', '~/.config/...', 'Flatpak overrides'], C),
    ('Homebrew', 'CLI tools on every OS, casks on macOS', ['brewfile'], C),
    ('Flatpak', 'GUI apps on Linux; gaming apps off Bazzite', ['flatpaks', 'flatpaks-gaming'], C),
    ('The os_build image', 'Linux system config and system apps', ['Ghostty', 'Albert', 'BPF tools', 'DNS over TLS', 'rootful podman.socket', 'kube.internal DNS'], C),
    ('k3d', 'An empty 4-node cluster on rootful Podman, for kube_local', ['kube-create', 'kube-up', 'kube-down', 'kube-delete'], C),
    ('One palette', 'Terminal, TUIs, Neovim, GNOME and Zen', ['home/.chezmoidata.toml'], D),
])
flow('repos-fit', 'How the repos fit', [
    ('1. os_build image', 'rootful podman.socket, kube-internal-dns', 'Linux only: *.kube.internal goes to 10.89.0.250 on k3d0', C),
    ('2. dotfiles: kube-create', 'network k3d-dev 10.89.0.0/24, bridge k3d0', 'Registry localhost:5050, cluster dev: 1 server + 3 agents, no CNI', C),
    ('3. kube_local: bootstrap.sh', 'Gateway API CRDs, Cilium, LB pool, BIND', 'Nodes Ready; kube.internal answered on 10.89.0.250', C),
    ('4. Flux', 'kube_local master on GitHub', 'Gateway, routes, ExternalDNS and apps, from the lessons', D),
])
bands('host-layout', 'What dotfiles and the image set up', [
    ('Host: the os_build image', 'Linux; on macOS a rootful Podman machine instead',
     ['podman.socket: rootful, group wheel', 'k8s-file log driver', 'DHCP DNS ignored (80-dns)', 'kube-internal-dns: resolvectl on k3d0'], C),
    ('Rootful Podman', 'Outside the cluster, so it survives kube-delete',
     ['k3d-registry.localhost, host port 5050'], C),
    ('Network k3d-dev, bridge k3d0', 'Node IPs pinned by kube-create',
     ['k3d-dev-serverlb: 6443 on 127.0.0.1', '25565, 30001-30004 to the LAN', 'server-0: controlplane, etcd, tainted', 'agent-0/1/2: i-0a1b2c3d4e5f6000N, eu-west-2a/b/c'], D),
])
