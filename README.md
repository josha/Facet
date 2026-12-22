# Facet performance

Latest: `cd616e8776d533cb2b678cdfbe283694e925ceb7` on 2026-12-22T175351Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 1.1322 | 1.1967 | 4029 | -0.1% |
| alert-present-dismiss | 3.3749 | 5.1970 | 589 | +1.5% |
| animation-interruption | 0.0193 | 0.0199 | 359 | +1.3% |
| async-image-burst | 0.0343 | 0.0360 | 469 | +0.1% |
| async-image-grid | 1.6570 | 2.4835 | 695 | +0.6% |
| collection-mutation | 0.2744 | 0.3122 | 2943 | -1.7% |
| control-motion | 0.1130 | 0.4188 | 1817 | +0.5% |
| dense-hud | 0.1654 | 0.1791 | 729 | -1.7% |
| dense-motion | 0.7706 | 1.1215 | 1575 | -0.6% |
| hud-binding-storm | 0.2079 | 0.2182 | 454 | -0.2% |
| lab-collection-churn | 0.3615 | 0.5304 | 5007 | +0.5% |
| lab-dense-scroll | 0.1213 | 0.1963 | 6101 | +0.9% |
| locale-textsize-change | 0.0373 | 0.0389 | 507 | -1.6% |
| native-scroll-drag | 0.0413 | 0.0542 | 2045 | -0.2% |
| navigation-customization | 0.0347 | 0.0398 | 3905 | -0.8% |
| picker-menu-open-close | 6.3602 | 8.8462 | 775 | -3.0% |
| picker-segmented-textsize | 0.0806 | 0.0924 | 916 | +1.6% |
| radial-menu-open-close | 2.7882 | 3.8254 | 2284 | +3.3% |
| screen-lifecycle-churn | 9.4119 | 13.8702 | 621 | +1.4% |
| scroll-focus-traversal | 0.3141 | 0.4758 | 1359 | -0.9% |
| settings-churn | 4.0136 | 5.8429 | 578 | -1.1% |
| shadow-storm | 0.0006 | 0.0006 | 2099 | +1.7% |
| stylesheet-state-churn | 0.2240 | 0.2612 | 2627 | -1.3% |
| theme-swap-assets | 2.1255 | 2.5990 | 5736 | +1.8% |
| theme-swap-flat | 1.1979 | 1.5658 | 3767 | +1.4% |
| theme-swap-metrics | 2.6795 | 3.1196 | 5525 | +1.0% |
| virtual-list-scroll | 0.1469 | 0.2177 | 4062 | +6.6% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.0943 | 0.1008 | -1.0% |
| collection-mutation | 0.0060 | 0.0082 | +0.5% |
| collection-selection-update | 0.0026 | 0.0030 | -0.0% |
| hud-binding-storm | 0.3320 | 0.3467 | +0.7% |
| motion-declarative | 0.6924 | 0.8786 | -1.1% |
| motion-explicit | 0.5116 | 0.7014 | -0.2% |
| mount-ramp | 224.6959 | 246.7082 | -1.5% |
| mount-ramp-inherited | 176.9500 | 201.3994 | -1.2% |
| mounted-slice-update-storm | 0.1343 | 0.1424 | +1.8% |
| outline-measured-update | 0.8478 | 1.1265 | +3.3% |
| reserved-slot-record-update | 0.3741 | 0.4163 | +1.4% |
| settings-churn | 0.0212 | 0.0263 | +1.3% |
| sparse-update-under-load | 0.0023 | 0.0030 | -0.4% |
| table-mutation | 0.2171 | 0.2524 | -1.4% |
| table-resize-drag | 1.1552 | 1.3564 | +0.0% |
| table-sort-values | 0.8429 | 1.0665 | +0.0% |
| table-source-refresh | 0.1467 | 0.2085 | +4.6% |
| textinput-typing-storm | 0.1685 | 0.3146 | -0.3% |
| timer-readout-storm | 0.1563 | 0.8995 | +1.0% |
| zz-yardstick-cpu-after | 1.9688 | 2.0078 | -0.1% |
| zz-yardstick-cpu-before | 1.9557 | 1.9721 | +1.1% |

## Scene p50 over the last 4 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 4
    line [0.7259, 0.7706, 0.9891, 1.1322]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 4
    line [2.3518, 2.8416, 3.5572, 3.3749]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 4
    line [0.0219, 0.0193, 0.0188, 0.0193]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 4
    line [0.0319, 0.0336, 0.0404, 0.0343]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 4
    line [1.6604, 1.6230, 1.6766, 1.6570]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 4
    line [0.2725, 0.2741, 0.3841, 0.2744]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 4
    line [0.1327, 0.1288, 0.1137, 0.1130]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 4
    line [0.0867, 0.1119, 0.1461, 0.1654]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 4
    line [0.6619, 0.7461, 0.7794, 0.7706]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 4
    line [0.1962, 0.1807, 0.1341, 0.2079]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 4
    line [0.2183, 0.2117, 0.3675, 0.3615]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 4
    line [0.1334, 0.1283, 0.1493, 0.1213]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 4
    line [0.0250, 0.0297, 0.0372, 0.0373]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 4
    line [0.0374, 0.0248, 0.0441, 0.0413]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 4
    line [0.0340, 0.0347, 0.0563, 0.0347]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 4
    line [4.8845, 6.5087, 6.4525, 6.3602]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 4
    line [0.0491, 0.0690, 0.0807, 0.0806]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 4
    line [2.5672, 2.6431, 3.7256, 2.7882]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 4
    line [15.5164, 11.1770, 12.3192, 9.4119]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 4
    line [0.3050, 0.2715, 0.2287, 0.3141]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 4
    line [2.5189, 2.7683, 3.8030, 4.0136]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 4
    line [0.0006, 0.0005, 0.0004, 0.0006]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 4
    line [0.2586, 0.2505, 0.2179, 0.2240]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 4
    line [2.5680, 2.6663, 2.1646, 2.1255]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 4
    line [1.6435, 1.6561, 1.2097, 1.1979]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 4
    line [2.4922, 2.3472, 1.8281, 2.6795]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 4
    line [0.1128, 0.1082, 0.1539, 0.1469]
```
