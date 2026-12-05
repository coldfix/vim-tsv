# Performance findings

Measured with `test/bench.sh` (20000 lines × 12 columns, 120×50 window; times
include `:profile` overhead, so only the relative numbers matter).

Baseline per event: tsv 4.8–5.4 ms, csv 10.1–10.6 ms. Horizontal scroll and
plain edits cost the same as vertical scrolling, although nothing relevant
changed.

Profile (self time, ~400 events): `PadLine` 1.78 s (csv), `ComputeTabStops`
0.71 s + `ComputeColumnWidth` 0.32 s (115k calls), `ExpandLine` 0.46 s,
`CellsToPopupLine` 0.19 s, `CropCells` 0.16 s, `PadRefresh` 0.35 s,
`PropType` 0.07 s (17k calls).

## Redundant calls found

1. **Everything is recomputed on every event.** Horizontal scroll, `TextChanged`
   without a change in the visible text, and repeated events all redo stop
   computation, popup text and padding.
2. **Duplicate triggers.** `BufEnter` and `WinEnter` both fire when entering a
   window; `VimResized` also triggers `WinScrolled`. The csv ftplugin runs
   `PadRefresh` from both, and `RefreshHeader` runs from the same set again.
3. **`vartabstop` is set unconditionally** in `SetTabs`, even if unchanged.
4. **`RefreshHeader` rebuilds and re-sets the popup text** on every call, also
   when stops, `leftcol`, width, header lines and `list`/`listchars` are the same.
5. **Per-call invariants recomputed in loops.**
   - `s:TabChars()` (`matchlist` on `listchars`) and `hlexists()` run once per
     header line / tab.
   - `tsv#get_opt` is called three times per `ComputeTabStops`, and once per
     line in `PadLine`.
   - `prop_type_get` runs for every coloured cell in `s:PropType`.
6. **`ComputeColumnWidth` is a function call per cell** (115k calls).
7. **`PadLine` does `matchstr` per delimiter** and one `prop_add` per padding
   cell.
8. **`PadRefresh` removes props from the whole buffer** and re-adds all visible
   ones, even if the stops are unchanged.
9. **`ExpandLine` calls `synID` per character** and allocates one dict per cell.

## Alternatives, in implementation order

| Step | Change | Expected gain | Risk |
|---|---|---|---|
| 1 | Skip refreshes when nothing relevant changed: cache `[changedtick, topline/range, leftcol, width]` per window and skip `SetTabs`/`PadRefresh` if unchanged; header only re-crops on horizontal scroll. Drop duplicate triggers (`WinEnter` + `BufEnter`, `VimResized` + `WinScrolled`). Guard `vartabstop` assignment. | High | Low |
| 2 | Inline/bulk width computation in `ComputeTabStops`; fetch options once. | Medium | Low |
| 3 | Make `PadLine` cheaper: one `prop_add_list` per refresh, no per-delimiter `matchstr`, options fetched once; restrict `prop_remove` to the previously padded range. | High (csv) | Low |
| 4 | Hoist invariants in the header code: `TabChars`, `hlexists`, prop-type existence cache. | Small | Trivial |
| 5 | Per-field instead of per-character `synID` and cells in `ExpandLine`. | Medium | Medium: header colouring may differ slightly |

## Not recommended now

- Debounce `TextChangedI` with a timer: changes behaviour (stale alignment).
- Replace csv text-prop alignment with another mechanism: redesign.

## Further ideas (not planned)

- Compare results from `bench.sh 200000 20` to see how buffer-size dependent
  costs scale.

## Wide files

`example/long.tsv` (507 lines × 228 columns): vertical scrolling was laggy
because the per-line column-max merge in `ComputeTabStops` ran in legacy
script. Moving it to the Vim9 `s:MergeMax` `:def` cut a scroll step from
20.6 ms to 9.1 ms (with `:profile` overhead; 200 steps, 120×50 window).
Rerun: `TSV_BENCH_FILE=../example/long.tsv test/bench.sh 0 200`.

Scrolling by one line still re-split and re-measured all ~48 visible lines.
`s:LineWidths` now caches the width list per line text (reset when
delim/tabstop_pad/tabstop_align change or after 500 entries), so only newly
visible lines are computed: 9.3 ms -> 2.2 ms per step. Generated files
(20000 × 12) are unchanged within noise (tsv ctrl-e 0.4-0.9 ms, csv 3-4 ms).

## Incremental padding

`PadRefresh` keeps the props of already padded lines when the text
(`changedtick`), stops and options are unchanged and the old and new visible
ranges overlap; it only removes props outside the new range and pads lines
entering it. Otherwise it clears and pads everything as before.
csv scroll step on `mt940.csv` x8 (2104 lines, 200 steps): 11.8 ms -> 4.0 ms.
Generated files (20000 x 12): within noise (3.9 vs 4.1 ms), as their stops
change while scrolling.
