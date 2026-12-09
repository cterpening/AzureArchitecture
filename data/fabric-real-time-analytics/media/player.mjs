// Attach once per playback attempt and supply a fresh, opaque session ID.
export function observePlayback(player, context, emit, clock = Date.now) {
  let phase = "idle";
  let changed = 0;
  let start;
  let startup = null;
  let played = 0;
  let stalled = 0;
  const listeners = [];

  function enter(next, now) {
    if (phase === "playing") played += now - changed;
    if (phase === "waiting") stalled += now - changed;
    phase = next;
    changed = now;
  }
  function listen(type, action) {
    player.addEventListener(type, action);
    listeners.push([type, action]);
  }
  function detach() {
    for (const [type, action] of listeners) player.removeEventListener(type, action);
  }
  function finish(outcome) {
    if (start === undefined) return;
    const end = clock();
    enter("finished", end);
    detach();
    emit({Envelope: {...context, schema: 1, endedAt: new Date(end).toISOString(),
      startupMs: startup, playedMs: played, stalledMs: stalled, outcome}});
  }
  listen("play", () => {
    if (start === undefined) {
      start = clock();
      enter("starting", start);
    }
  });
  listen("playing", () => {
    if (start === undefined || phase === "playing") return;
    const now = clock();
    if (startup === null) startup = now - start;
    enter("playing", now);
  });
  listen("waiting", () => {
    if (phase === "playing") enter("waiting", clock());
  });
  listen("pause", () => {
    if (start !== undefined) enter("paused", clock());
  });
  listen("ended", () => finish("ended"));
  listen("error", () => finish("error"));
  return detach;
}
