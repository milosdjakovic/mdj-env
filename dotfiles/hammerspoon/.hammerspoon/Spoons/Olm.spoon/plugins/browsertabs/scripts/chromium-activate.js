function run(argv) {
  const app = Application(argv[0]);
  if (!app.running()) return JSON.stringify({ ok: false });
  const win = windowById(app, argv[1]);
  if (!win) return JSON.stringify({ ok: false });

  // The tab was numbered when the list was built and the numbers move whenever a tab is opened or
  // closed in the meantime, so the position is checked against the URL that came with it and only
  // trusted when the two still agree. The position is preferred rather than the URL because a
  // window very often holds the same address more than once, and when nothing has drifted the
  // position is the one that says which of them was meant.
  let idx = parseInt(argv[2], 10);
  try {
    const urls = win.tabs.url();
    const want = argv[3] || "";
    if (want && urls[idx - 1] !== want) {
      const found = urls.indexOf(want);
      if (found >= 0) idx = found + 1;
    }
  } catch (e) {}

  try { win.activeTabIndex = idx; } catch (e) { return JSON.stringify({ ok: false }); }
  try { if (win.minimized()) win.minimized = false; } catch (e) {}
  try { win.index = 1; } catch (e) {}
  const r = { ok: true };
  try { r.name = win.name(); } catch (e) {}
  return JSON.stringify(r);
}
