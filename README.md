# Facet performance

Latest: `87cd9926533e1fa50f72b9ea6aca09e783c6bd49` on 2026-12-22T184434Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.9545 | 1.0436 | 4021 | +0.2% |
| alert-present-dismiss | 2.6387 | 3.8016 | 574 | +1.3% |
| animation-interruption | 0.0190 | 0.0194 | 359 | +0.4% |
| async-image-burst | 0.0428 | 0.0471 | 461 | -1.2% |
| async-image-grid | 1.6281 | 2.6482 | 687 | -1.8% |
| collection-mutation | 0.3493 | 0.3920 | 2951 | +1.2% |
| control-motion | 0.1120 | 0.4183 | 1809 | +2.7% |
| dense-hud | 0.1385 | 0.1492 | 720 | +1.0% |
| dense-motion | 0.7955 | 1.1931 | 1575 | +1.2% |
| hud-binding-storm | 0.1775 | 0.1866 | 454 | -1.2% |
| lab-collection-churn | 0.2772 | 0.4327 | 5007 | -1.7% |
| lab-dense-scroll | 0.1432 | 0.2170 | 6125 | -1.0% |
| locale-textsize-change | 0.0379 | 0.0397 | 515 | -1.1% |
| native-scroll-drag | 0.0324 | 0.0410 | 2037 | +1.7% |
| navigation-customization | 0.0445 | 0.0512 | 3904 | -0.0% |
| picker-menu-open-close | 6.5878 | 9.0150 | 768 | -3.2% |
| picker-segmented-textsize | 0.0799 | 0.0914 | 908 | -0.6% |
| radial-menu-open-close | 3.3709 | 4.5338 | 2283 | +0.8% |
| screen-lifecycle-churn | 9.3454 | 13.1701 | 564 | +0.6% |
| scroll-focus-traversal | 0.2692 | 0.4054 | 1359 | +0.8% |
| settings-churn | 3.6344 | 5.1265 | 578 | +0.2% |
| shadow-storm | 0.0005 | 0.0006 | 2091 | +0.2% |
| stylesheet-state-churn | 0.2297 | 0.2696 | 2627 | +0.5% |
| theme-swap-assets | 2.1048 | 2.5964 | 5720 | +2.2% |
| theme-swap-flat | 1.1698 | 1.4669 | 3759 | +0.7% |
| theme-swap-metrics | 2.3553 | 2.7557 | 5540 | -0.1% |
| virtual-list-scroll | 0.1111 | 0.1661 | 4062 | +8.8% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.0930 | 0.0993 | -0.1% |
| collection-mutation | 0.0061 | 0.0080 | -0.1% |
| collection-selection-update | 0.0024 | 0.0027 | +3.0% |
| hud-binding-storm | 0.3329 | 0.3470 | -0.6% |
| motion-declarative | 0.8600 | 1.0609 | +0.6% |
| motion-explicit | 0.5248 | 0.7224 | +2.3% |
| mount-ramp | 177.5594 | 196.7068 | -0.8% |
| mount-ramp-inherited | 168.4974 | 178.6656 | -0.6% |
| mounted-slice-update-storm | 0.1328 | 0.1393 | -0.5% |
| outline-measured-update | 0.8634 | 1.2070 | +0.7% |
| reserved-slot-record-update | 0.2785 | 0.3160 | -3.2% |
| settings-churn | 0.0218 | 0.0271 | +2.0% |
| sparse-update-under-load | 0.0031 | 0.0036 | -0.0% |
| table-mutation | 0.2157 | 0.2629 | +3.2% |
| table-resize-drag | 0.9044 | 1.1039 | -0.3% |
| table-sort-values | 0.8127 | 1.2405 | -0.1% |
| table-source-refresh | 0.1405 | 0.1984 | +11.5% |
| textinput-typing-storm | 0.1756 | 0.3173 | +1.8% |
| timer-readout-storm | 0.1323 | 0.7654 | +1.1% |
| zz-yardstick-cpu-after | 1.8120 | 1.8263 | -0.5% |
| zz-yardstick-cpu-before | 1.8300 | 1.8373 | +0.3% |

## Scene p50 over the last 5 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 5
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 5
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 5
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 5
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 5
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 5
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 5
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 5
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 5
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 5
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 5
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 5
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 5
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 5
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 5
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 5
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 5
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 5
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 5
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 5
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 5
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 5
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 5
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 5
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 5
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 5
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 5
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111]
```
