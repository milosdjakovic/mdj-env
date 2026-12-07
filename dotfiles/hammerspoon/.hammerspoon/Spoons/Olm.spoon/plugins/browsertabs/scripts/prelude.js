function windowById(app, wid) {
  const want = String(wid);
  const asNumber = Number(want);
  if (!isNaN(asNumber)) {
    try {
      const w = app.windows.byId(asNumber);
      if (String(w.id()) === want) return w;
    } catch (e) {}
  }
  try {
    const w = app.windows.byId(want);
    if (String(w.id()) === want) return w;
  } catch (e) {}
  return null;
}
