# Facet performance

Latest: `38fff6d2318ad20ca6d09aa9b1d7d7b6d8460578` on 2026-12-22T201628Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.6912 | 0.7404 | 4021 | +0.8% |
| alert-present-dismiss | 2.6725 | 3.7993 | 586 | +3.2% |
| animation-interruption | 0.0268 | 0.0280 | 367 | +0.3% |
| async-image-burst | 0.0280 | 0.0307 | 469 | +0.1% |
| async-image-grid | 1.7507 | 2.7128 | 694 | +0.2% |
| collection-mutation | 0.2746 | 0.3101 | 2950 | -2.8% |
| control-motion | 0.1090 | 0.3993 | 1817 | -0.8% |
| dense-hud | 0.0871 | 0.0936 | 729 | +0.7% |
| dense-motion | 0.7452 | 1.1610 | 1575 | +1.4% |
| hud-binding-storm | 0.1921 | 0.2013 | 463 | -2.1% |
| lab-collection-churn | 0.2403 | 0.3461 | 5015 | +0.1% |
| lab-dense-scroll | 0.1534 | 0.2379 | 6125 | +0.0% |
| locale-textsize-change | 0.0284 | 0.0321 | 515 | -1.6% |
| native-scroll-drag | 0.0269 | 0.0349 | 2037 | +0.4% |
| navigation-customization | 0.0398 | 0.0446 | 3898 | -1.7% |
| picker-menu-open-close | 6.4210 | 9.1517 | 783 | -0.5% |
| picker-segmented-textsize | 0.0667 | 0.0753 | 908 | +0.3% |
| radial-menu-open-close | 2.7107 | 3.5574 | 2292 | +1.2% |
| screen-lifecycle-churn | 15.4508 | 21.6357 | 660 | +1.7% |
| scroll-focus-traversal | 0.2999 | 0.4436 | 1359 | +1.7% |
| settings-churn | 2.4153 | 3.5663 | 586 | -3.8% |
| shadow-storm | 0.0005 | 0.0006 | 2099 | +3.2% |
| stylesheet-state-churn | 0.1961 | 0.2348 | 2627 | -1.2% |
| theme-swap-assets | 1.9731 | 2.4404 | 5736 | -2.2% |
| theme-swap-flat | 1.1477 | 1.3617 | 3775 | -0.2% |
| theme-swap-metrics | 2.5613 | 2.9009 | 5533 | +1.2% |
| virtual-list-scroll | 0.1164 | 0.1752 | 4054 | -0.5% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1712 | 0.1809 | -0.6% |
| collection-mutation | 0.0077 | 0.0106 | +0.9% |
| collection-selection-update | 0.0015 | 0.0018 | +3.5% |
| hud-binding-storm | 0.3202 | 0.3398 | +0.1% |
| motion-declarative | 0.6008 | 0.7843 | -0.2% |
| motion-explicit | 0.4853 | 0.6561 | +0.1% |
| mount-ramp | 164.6705 | 177.6864 | +0.0% |
| mount-ramp-inherited | 177.2512 | 188.7141 | -0.3% |
| mounted-slice-update-storm | 0.2356 | 0.2545 | -0.1% |
| outline-measured-update | 1.1224 | 1.4688 | -1.1% |
| reserved-slot-record-update | 0.2171 | 0.2393 | +9.2% |
| settings-churn | 0.0169 | 0.0225 | -1.0% |
| sparse-update-under-load | 0.0021 | 0.0025 | -0.2% |
| table-mutation | 0.2107 | 0.2373 | +0.9% |
| table-resize-drag | 0.9567 | 1.1094 | +0.3% |
| table-sort-values | 0.9035 | 1.1339 | +0.4% |
| table-source-refresh | 0.2452 | 0.3566 | -2.5% |
| textinput-typing-storm | 0.2321 | 0.3786 | +0.8% |
| timer-readout-storm | 0.0903 | 0.5213 | +1.5% |
| zz-yardstick-cpu-after | 1.7160 | 1.7218 | -2.6% |
| zz-yardstick-cpu-before | 1.7407 | 1.7419 | -0.4% |

## Scene p50 over the last 6 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 6
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 6
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 6
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 6
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 6
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 6
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 6
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 6
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 6
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 6
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 6
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 6
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 6
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 6
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 6
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 6
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 6
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 6
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 6
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 6
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 6
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 6
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 6
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 6
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 6
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 6
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 6
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164]
```
