# Facet performance

Latest: `93c9f8bcef19f0c15c8b5e6e1497055c0dc2f6f9` on 2026-12-23T021838Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 1.1344 | 1.1918 | 4021 | +0.8% |
| alert-present-dismiss | 2.1583 | 3.0800 | 589 | +0.7% |
| animation-interruption | 0.0300 | 0.0308 | 359 | +1.4% |
| async-image-burst | 0.0356 | 0.0371 | 477 | +0.9% |
| async-image-grid | 2.3090 | 3.3367 | 678 | -0.1% |
| collection-mutation | 0.3436 | 0.3900 | 2942 | +1.4% |
| control-motion | 0.1680 | 0.6046 | 1817 | -0.3% |
| dense-hud | 0.1651 | 0.1789 | 729 | -1.2% |
| dense-motion | 0.7510 | 1.1648 | 1583 | -0.3% |
| hud-binding-storm | 0.1814 | 0.1914 | 447 | -0.1% |
| lab-collection-churn | 0.1996 | 0.3058 | 5015 | +0.8% |
| lab-dense-scroll | 0.1979 | 0.2924 | 6125 | +2.9% |
| locale-textsize-change | 0.0297 | 0.0318 | 515 | -0.1% |
| native-scroll-drag | 0.0224 | 0.0297 | 2037 | +1.0% |
| navigation-customization | 0.0508 | 0.0549 | 3905 | +1.9% |
| picker-menu-open-close | 6.6172 | 9.2245 | 743 | -0.8% |
| picker-segmented-textsize | 0.0683 | 0.0756 | 916 | -0.4% |
| radial-menu-open-close | 3.4286 | 4.2714 | 2292 | +0.1% |
| screen-lifecycle-churn | 14.8741 | 21.5562 | 660 | +2.1% |
| scroll-focus-traversal | 0.2705 | 0.4028 | 1359 | +1.3% |
| settings-churn | 4.0127 | 5.7597 | 586 | -1.6% |
| shadow-storm | 0.0005 | 0.0005 | 2099 | -3.5% |
| stylesheet-state-churn | 0.3270 | 0.3710 | 2619 | +2.6% |
| theme-swap-assets | 3.1927 | 3.8348 | 5672 | +0.5% |
| theme-swap-flat | 1.7727 | 2.2161 | 3775 | -0.5% |
| theme-swap-metrics | 2.3980 | 2.7758 | 5533 | +1.8% |
| virtual-list-scroll | 0.0909 | 0.1360 | 4061 | -0.1% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1532 | 0.1602 | -0.6% |
| collection-mutation | 0.0084 | 0.0109 | +0.3% |
| collection-selection-update | 0.0027 | 0.0031 | +0.8% |
| hud-binding-storm | 0.3256 | 0.3394 | -2.0% |
| motion-declarative | 0.7786 | 0.9735 | +0.2% |
| motion-explicit | 0.8006 | 1.0231 | -0.1% |
| mount-ramp | 121.3413 | 133.0937 | +0.0% |
| mount-ramp-inherited | 169.0638 | 180.7014 | +0.8% |
| mounted-slice-update-storm | 0.2184 | 0.2293 | -1.1% |
| outline-measured-update | 1.2555 | 1.6635 | +0.8% |
| reserved-slot-record-update | 0.3692 | 0.3997 | +0.7% |
| settings-churn | 0.0171 | 0.0226 | -1.4% |
| sparse-update-under-load | 0.0025 | 0.0030 | -5.9% |
| table-mutation | 0.3068 | 0.3562 | +0.2% |
| table-resize-drag | 0.7889 | 0.9096 | -0.3% |
| table-sort-values | 0.8127 | 1.0604 | +0.5% |
| table-source-refresh | 0.2167 | 0.3566 | +0.6% |
| textinput-typing-storm | 0.2523 | 0.4161 | -0.8% |
| timer-readout-storm | 0.1528 | 0.8688 | -2.3% |
| zz-yardstick-cpu-after | 2.1631 | 2.2169 | +0.3% |
| zz-yardstick-cpu-before | 2.1999 | 2.2368 | +0.5% |

## Scene p50 over the last 9 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 9
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205, 1.1344]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 9
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431, 2.1583]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 9
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181, 0.0300]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 9
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284, 0.0356]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 9
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520, 2.3090]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 9
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776, 0.3436]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 9
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845, 0.1680]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 9
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646, 0.1651]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 9
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105, 0.7510]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 9
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800, 0.1814]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 9
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185, 0.1996]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 9
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225, 0.1979]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 9
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189, 0.0297]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 9
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347, 0.0224]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 9
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400, 0.0508]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 9
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147, 6.6172]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 9
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465, 0.0683]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 9
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043, 3.4286]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 9
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779, 14.8741]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 9
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660, 0.2705]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 9
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900, 4.0127]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 9
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 9
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399, 0.3270]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 9
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421, 3.1927]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 9
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682, 1.7727]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 9
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610, 2.3980]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 9
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420, 0.0909]
```
