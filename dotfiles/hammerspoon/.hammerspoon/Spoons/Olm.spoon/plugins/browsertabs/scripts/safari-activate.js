function run(argv) {
  const app = Application(argv[0]);
  if (!app.running()) return JSON.stringify({ ok: false });
  const win = windowById(app, argv[1]);
  if (!win) return JSON.stringify({ ok: false });

  // The tab numbers move whenever a tab is opened or closed after the list was built, so the
  // position is checked against the URL and only trusted when the two still agree. The position
  // wins when they do, since a window often holds the same address more than once.
  let idx = parseInt(argv[2], 10);
  try {
    const urls = win.tabs.url();
    const want = argv[3] || "";
    if (want && urls[idx - 1] !== want) {
      const found = urls.indexOf(want);
      if (found >= 0) idx = found + 1;
    }
  } catch (e) {}

  try { win.currentTab = win.tabs[idx - 1]; } catch (e) { return JSON.stringify({ ok: false }); }
  try { if (win.miniaturized()) win.miniaturized = false; } catch (e) {}
  try { win.index = 1; } catch (e) {}
  const r = { ok: true };
  try { r.name = win.name(); } catch (e) {}
  return JSON.stringify(r);
}
