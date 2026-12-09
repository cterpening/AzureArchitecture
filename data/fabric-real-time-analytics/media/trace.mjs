// Emit a reproducible browser-event trace as newline-delimited JSON.
import {observePlayback} from "./player.mjs";

const base = process.argv[2] === "--recent" ? Math.floor(Date.now() / 300000) * 300000 - 300000 :
  Date.parse("2026-01-15T12:00:00Z");
function run(index, offset, cdn, events) {
  let now = base + offset;
  const player = new EventTarget();
  const context = {sessionId: `demo-${base}-${index}`, region: "east", device: "web",
    cdn, contentId: "sample-film"};
  observePlayback(player, context, summary => console.log(JSON.stringify(summary)), () => now);
  for (const [elapsed, name] of events) {
    now = base + offset + elapsed;
    player.dispatchEvent(new Event(name));
  }
}
const stall = [[0,"play"], [1000,"playing"], [5000,"waiting"], [5001,"waiting"], [9000,"playing"], [11000,"ended"]];
const clear = [[0,"play"], [500,"playing"], [3500,"pause"], [6500,"playing"], [9500,"ended"]];
run(1, 0, "cdn-a", stall);
run(2, 15000, "cdn-a", stall);
run(3, 10000, "cdn-b", clear);
run(4, 25000, "cdn-b", clear);
run(5, 20000, "cdn-c", [[0,"play"], [100,"error"]]);
run(6, 300000, "cdn-a", clear);
run(7, 315000, "cdn-a", clear);
