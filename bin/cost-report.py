#!/usr/bin/env python3
"""Estimate Claude Code session cost in dollars from local transcripts.

Usage: cost-report.py [--days N | [--since YYYY-MM-DD] [--until YYYY-MM-DD]] [--out FILE]
  --days N   compare the last N days with the N days before them
  otherwise  one report for the date range (default: all history)
Dates are UTC and inclusive. Each request is priced by its own model from PRICES
(list price per million tokens: input, output, cache-read multiplier of input;
cache writes are 1.25x input for 5 minutes and 2x for 1 hour). Update PRICES when
prices change or a new model appears; requests on a model not listed are counted
but not priced, and reported. Estimates, not a bill.
"""
import argparse, collections, datetime, glob, json, os

PRICES = {  # model: (input, output, cache-read multiplier)
    'claude-opus-5-5': (4.0, 20.0, 0.05),
    'claude-sonnet-5-5': (2.0, 10.0, 0.05),
    'claude-haiku-5-5': (0.10, 0.50, 0.05),
}
BIG_CONTEXT = 200000   # tokens in one request's context
BIG_RESULT = 10000     # characters in one tool result


def short(model):
    return model.replace('claude-', '')


def measure(since, until):
    root = os.path.expanduser('~/.claude/projects')
    tot = collections.defaultdict(lambda: collections.defaultdict(float))
    models = collections.defaultdict(float)
    unpriced = collections.Counter()
    sess = collections.defaultdict(lambda: collections.defaultdict(float))
    sizes, seen = [], set()
    for f in glob.glob(root + '/*/*.jsonl') + glob.glob(root + '/*/*/subagents/*.jsonl'):
        sub = '/subagents/' in f
        kind = 'sub' if sub else 'main'
        sid = f.split('/')[-3] if sub else os.path.basename(f)[:-6]
        for l in open(f, errors='replace'):
            try:
                d = json.loads(l)
            except Exception:
                continue
            day = (d.get('timestamp') or '')[:10]
            if not day or day < since or day > until:
                continue
            m = d.get('message')
            if d.get('type') == 'assistant' and isinstance(m, dict) and m.get('usage'):
                mid = m.get('id') or d.get('requestId')
                if mid in seen:
                    continue
                seen.add(mid)
                if str(m.get('model')).startswith('<'):  # local pseudo-messages, not billed
                    continue
                u = m['usage']
                inp, out = u.get('input_tokens') or 0, u.get('output_tokens') or 0
                cr = u.get('cache_read_input_tokens') or 0
                cc = u.get('cache_creation') or {}
                w1h = cc.get('ephemeral_1h_input_tokens') or 0
                w5m = (u.get('cache_creation_input_tokens') or 0) - w1h
                ctx = inp + cr + w5m + w1h
                t = tot[kind]
                t['req'] += 1; t['cr'] += cr; t['out'] += out
                t['big'] += ctx > BIG_CONTEXT
                s = sess[sid]
                s['req'] += 1; s['peak'] = max(s['peak'], ctx)
                price = PRICES.get(m.get('model'))
                if not price:
                    unpriced[m.get('model')] += 1
                    continue
                pin, pout, rd = price
                usd = (inp * pin + out * pout + cr * pin * rd + w5m * pin * 1.25 + w1h * pin * 2.0) / 1e6
                t['usd'] += usd
                t['priced'] += 1
                models[short(m['model'])] += usd
                s['usd'] += usd
                if sub:
                    s['sub_usd'] += usd
            elif d.get('type') == 'user' and isinstance(m, dict) and isinstance(m.get('content'), list):
                for c in m['content']:
                    if isinstance(c, dict) and c.get('type') == 'tool_result':
                        x = c.get('content')
                        sizes.append(len(x) if isinstance(x, str) else
                                     sum(len(y.get('text', '')) for y in x if isinstance(y, dict)) if isinstance(x, list) else 0)
    sizes.sort()
    total = (tot['main']['usd'] + tot['sub']['usd']) or 1
    r = {}
    for k in ('main', 'sub'):
        t, n = tot[k], (tot[k]['req'] or 1)
        r[k + ' requests'] = (t['req'], '%.0f')
        r[k + ' total $'] = (t['usd'], '%.2f')
        r[k + ' $ per request'] = (t['usd'] / (t['priced'] or 1), '%.4f')
        r[k + ' cache-read per request'] = (t['cr'] / n, '%.0f')
        r[k + ' output per request'] = (t['out'] / n, '%.0f')
    r['main requests over %dK context %%' % (BIG_CONTEXT // 1000)] = (100 * tot['main']['big'] / (tot['main']['req'] or 1), '%.0f')
    r['subagent share of $ %'] = (100 * tot['sub']['usd'] / total, '%.0f')
    for mo, v in sorted(models.items()):
        r['$ share ' + mo + ' %'] = (100 * v / total, '%.0f')
    if sizes:
        r['tool result p90 chars'] = (sizes[min(len(sizes) - 1, int(len(sizes) * .9))], '%.0f')
        r['chars in results >%dK %%' % (BIG_RESULT // 1000)] = (100 * sum(n for n in sizes if n > BIG_RESULT) / (sum(sizes) or 1), '%.0f')
    return r, sess, unpriced


def day(s):
    try:
        return datetime.date.fromisoformat(s)
    except ValueError:
        raise argparse.ArgumentTypeError('not a date YYYY-MM-DD: %s' % s)


ap = argparse.ArgumentParser()
ap.add_argument('--days', type=int)
ap.add_argument('--since', type=day)
ap.add_argument('--until', type=day)
ap.add_argument('--out')
a = ap.parse_args()
if a.days is not None and a.days < 1:
    ap.error('--days must be 1 or more')
if a.days and (a.since or a.until):
    ap.error('use --days or --since/--until, not both')
if a.since and a.until and a.since > a.until:
    ap.error('--since is after --until')

lines = []
if a.days:
    today = datetime.datetime.now(datetime.timezone.utc).date()
    cut = today - datetime.timedelta(days=a.days - 1)
    prev_end = cut - datetime.timedelta(days=1)
    prev_start = prev_end - datetime.timedelta(days=a.days - 1)
    old, _, un0 = measure(str(prev_start), str(prev_end))
    new, sess, un1 = measure(str(cut), str(today))
    unpriced = un0 + un1
    lines += ['previous %s to %s | recent %s to %s (UTC)' % (prev_start, prev_end, cut, today),
              '%-34s %12s %12s %8s' % ('', 'previous', 'recent', 'change')]
    for k in list(new) + [k for k in old if k not in new]:
        fmt = (new.get(k) or old[k])[1]
        o, n = (old.get(k) or (0, fmt))[0], (new.get(k) or (0, fmt))[0]
        ro, rn = float(fmt % o), float(fmt % n)
        ch = '%+.0f%%' % (100 * (rn - ro) / ro) if ro else 'n/a'
        lines.append('%-34s %12s %12s %8s' % (k, fmt % o, fmt % n, ch))
else:
    new, sess, unpriced = measure(str(a.since or '0000-00-00'), str(a.until or '9999-99-99'))
    lines.append('range: %s to %s (UTC)' % (a.since or 'start', a.until or 'now'))
    lines += ['%-34s %12s' % (k, fmt % v) for k, (v, fmt) in new.items()]
if not new['main requests'][0] and not new['sub requests'][0]:
    lines.append('no transcripts found in this range under ~/.claude/projects')
top = sorted(sess.items(), key=lambda x: -x[1]['usd'])[:3]
if top and top[0][1]['usd']:
    lines.append('\ncostliest sessions in the range (id, $ incl. subagents, subagent $, requests, peak context tokens):')
    lines += ['  %s  $%.2f  $%.2f  %d  %dK' % (sid[:8], s['usd'], s['sub_usd'], s['req'], s['peak'] // 1000) for sid, s in top]
if unpriced:
    lines.append('unpriced requests (add the model to PRICES): ' + ', '.join('%s x%d' % (m, n) for m, n in unpriced.items()))
txt = '\n'.join(lines)
print(txt)
if a.out:
    open(os.path.expanduser(a.out), 'w').write(txt + '\n')
