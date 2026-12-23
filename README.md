# Facet performance

Latest: `c878ff94799299e5692d9ac70836ee80b2da639c` on 2026-12-23T073234Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.9948 | 1.0384 | 3111 | +0.4% |
| alert-present-dismiss | 3.0361 | 4.4237 | 558 | +2.3% |
| animation-interruption | 0.0396 | 0.0434 | 338 | -1.5% |
| async-image-burst | 0.0305 | 0.0332 | 419 | +2.1% |
| async-image-grid | 2.5885 | 3.3723 | 573 | +0.4% |
| collection-mutation | 0.2766 | 0.3022 | 2301 | +1.3% |
| control-motion | 0.1678 | 0.6714 | 1470 | -0.4% |
| dense-hud | 0.1553 | 0.1714 | 595 | -0.9% |
| dense-motion | 0.5516 | 0.7519 | 1333 | +0.7% |
| hud-binding-storm | 0.2493 | 0.2661 | 417 | +0.1% |
| lab-collection-churn | 0.2904 | 0.4394 | 4020 | -4.4% |
| lab-dense-scroll | 0.2018 | 0.3049 | 4937 | +0.9% |
| locale-textsize-change | 0.0224 | 0.0235 | 452 | -0.7% |
| native-scroll-drag | 0.0359 | 0.0523 | 1704 | -2.2% |
| navigation-customization | 0.0422 | 0.0460 | 3021 | -0.7% |
| picker-menu-open-close | 4.5146 | 5.9694 | 724 | -0.3% |
| picker-segmented-textsize | 0.0527 | 0.0602 | 829 | -1.6% |
| radial-menu-open-close | 3.1274 | 3.9464 | 2070 | -0.5% |
| screen-lifecycle-churn | 15.2628 | 19.3561 | 677 | +0.2% |
| scroll-focus-traversal | 0.3775 | 0.5646 | 1185 | -3.9% |
| settings-churn | 3.8670 | 5.1321 | 426 | -0.4% |
| shadow-storm | 0.0006 | 0.0007 | 1426 | -1.1% |
| stylesheet-state-churn | 0.3077 | 0.3359 | 2035 | +1.5% |
| theme-swap-assets | 1.5268 | 1.7970 | 4444 | -1.6% |
| theme-swap-flat | 0.3389 | 0.3700 | 3222 | -0.3% |
| theme-swap-metrics | 1.6845 | 1.8619 | 4354 | -1.0% |
| virtual-list-scroll | 0.1287 | 0.1824 | 3371 | +2.3% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1739 | 0.1880 | +0.2% |
| collection-mutation | 0.0083 | 0.0113 | +0.1% |
| collection-selection-update | 0.0024 | 0.0028 | -0.9% |
| hud-binding-storm | 0.2276 | 0.2394 | -1.0% |
| motion-declarative | 0.5728 | 0.7932 | +0.9% |
| motion-explicit | 0.7190 | 0.9500 | +0.5% |
| mount-ramp | 161.8436 | 181.3505 | -4.5% |
| mount-ramp-inherited | 194.2897 | 205.9669 | +1.6% |
| mounted-slice-update-storm | 0.2450 | 0.2640 | +0.9% |
| outline-measured-update | 1.3738 | 1.6680 | +0.6% |
| reserved-slot-record-update | 0.3312 | 0.3535 | +0.5% |
| settings-churn | 0.0114 | 0.0143 | -2.9% |
| sparse-update-under-load | 0.0020 | 0.0021 | +1.4% |
| table-mutation | 0.3035 | 0.3311 | +0.3% |
| table-resize-drag | 1.0128 | 1.2029 | -2.1% |
| table-sort-values | 1.1171 | 1.3360 | -0.0% |
| table-source-refresh | 0.2118 | 0.3300 | -0.4% |
| textinput-typing-storm | 0.3100 | 0.4744 | -0.4% |
| timer-readout-storm | 0.1247 | 0.7976 | +0.3% |
| zz-yardstick-cpu-after | 2.2271 | 2.2549 | +0.2% |
| zz-yardstick-cpu-before | 2.2021 | 2.2454 | -0.4% |

## Scene p50 over the last 10 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 10
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205, 1.1344, 0.9948]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 10
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431, 2.1583, 3.0361]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 10
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181, 0.0300, 0.0396]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 10
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284, 0.0356, 0.0305]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 10
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520, 2.3090, 2.5885]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 10
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776, 0.3436, 0.2766]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 10
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845, 0.1680, 0.1678]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 10
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646, 0.1651, 0.1553]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 10
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105, 0.7510, 0.5516]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 10
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800, 0.1814, 0.2493]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 10
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185, 0.1996, 0.2904]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 10
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225, 0.1979, 0.2018]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 10
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189, 0.0297, 0.0224]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 10
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347, 0.0224, 0.0359]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 10
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400, 0.0508, 0.0422]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 10
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147, 6.6172, 4.5146]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 10
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465, 0.0683, 0.0527]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 10
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043, 3.4286, 3.1274]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 10
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779, 14.8741, 15.2628]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 10
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660, 0.2705, 0.3775]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 10
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900, 4.0127, 3.8670]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 10
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005, 0.0005, 0.0006]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 10
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399, 0.3270, 0.3077]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 10
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421, 3.1927, 1.5268]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 10
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682, 1.7727, 0.3389]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 10
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610, 2.3980, 1.6845]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 10
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420, 0.0909, 0.1287]
```
