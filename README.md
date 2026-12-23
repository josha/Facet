# Facet performance

Latest: `25155e5d27433cab8f70c46baf510dd514512033` on 2026-12-23T100016Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 1.0386 | 1.0907 | 3120 | -0.8% |
| alert-present-dismiss | 2.7834 | 3.8581 | 549 | +0.5% |
| animation-interruption | 0.0351 | 0.0383 | 338 | +1.2% |
| async-image-burst | 0.0406 | 0.0454 | 419 | +0.8% |
| async-image-grid | 2.4825 | 3.1920 | 573 | +1.4% |
| collection-mutation | 0.3534 | 0.3817 | 2295 | +0.7% |
| control-motion | 0.1220 | 0.4417 | 1475 | +0.7% |
| dense-hud | 0.1546 | 0.1688 | 596 | +2.8% |
| dense-motion | 0.5862 | 0.9431 | 1323 | -0.0% |
| hud-binding-storm | 0.2242 | 0.2376 | 427 | -1.3% |
| lab-collection-churn | 0.2488 | 0.3703 | 4042 | +1.8% |
| lab-dense-scroll | 0.1938 | 0.2888 | 4977 | +0.2% |
| locale-textsize-change | 0.0211 | 0.0224 | 454 | -0.2% |
| native-scroll-drag | 0.0417 | 0.0584 | 1704 | -6.4% |
| navigation-customization | 0.0565 | 0.0637 | 3023 | +1.0% |
| picker-menu-open-close | 4.9638 | 7.4202 | 695 | +0.1% |
| picker-segmented-textsize | 0.0531 | 0.0663 | 839 | +1.7% |
| radial-menu-open-close | 4.0297 | 4.8964 | 2063 | -0.1% |
| screen-lifecycle-churn | 14.2340 | 19.7447 | 623 | +1.0% |
| scroll-focus-traversal | 0.4774 | 0.6290 | 1192 | +1.3% |
| settings-churn | 3.9838 | 5.6035 | 419 | -0.3% |
| shadow-storm | 0.0007 | 0.0007 | 1422 | -1.4% |
| stylesheet-state-churn | 0.2514 | 0.2736 | 2068 | -2.4% |
| theme-swap-assets | 1.1684 | 1.3993 | 4536 | -0.7% |
| theme-swap-flat | 0.2983 | 0.3266 | 3313 | -0.9% |
| theme-swap-metrics | 1.6032 | 1.6950 | 4446 | +0.8% |
| virtual-list-scroll | 0.1233 | 0.1772 | 3378 | +1.5% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1770 | 0.1870 | +2.1% |
| collection-mutation | 0.0083 | 0.0107 | -0.3% |
| collection-selection-update | 0.0025 | 0.0027 | -3.8% |
| hud-binding-storm | 0.2548 | 0.2683 | +1.1% |
| motion-declarative | 0.7576 | 0.9981 | +0.3% |
| motion-explicit | 0.6539 | 0.8431 | +1.4% |
| mount-ramp | 150.6893 | 161.5261 | -0.1% |
| mount-ramp-inherited | 184.2389 | 199.0865 | +0.2% |
| mounted-slice-update-storm | 0.2486 | 0.2608 | +1.0% |
| outline-measured-update | 1.3738 | 1.6714 | +1.0% |
| reserved-slot-record-update | 0.3580 | 0.3935 | -1.6% |
| settings-churn | 0.0135 | 0.0173 | +9.8% |
| sparse-update-under-load | 0.0026 | 0.0028 | +1.3% |
| table-mutation | 0.2369 | 0.2562 | +0.9% |
| table-resize-drag | 0.9920 | 1.1609 | +1.0% |
| table-sort-values | 1.1292 | 1.3198 | -0.8% |
| table-source-refresh | 0.2289 | 0.3447 | -1.1% |
| textinput-typing-storm | 0.2788 | 0.4369 | +2.0% |
| timer-readout-storm | 0.1386 | 0.7997 | -0.7% |
| zz-yardstick-cpu-after | 2.2267 | 2.2868 | -1.9% |
| zz-yardstick-cpu-before | 2.0447 | 2.2043 | +2.0% |

## Scene p50 over the last 11 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 11
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205, 1.1344, 0.9948, 1.0386]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 11
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431, 2.1583, 3.0361, 2.7834]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 11
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181, 0.0300, 0.0396, 0.0351]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 11
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284, 0.0356, 0.0305, 0.0406]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 11
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520, 2.3090, 2.5885, 2.4825]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 11
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776, 0.3436, 0.2766, 0.3534]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 11
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845, 0.1680, 0.1678, 0.1220]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 11
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646, 0.1651, 0.1553, 0.1546]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 11
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105, 0.7510, 0.5516, 0.5862]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 11
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800, 0.1814, 0.2493, 0.2242]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 11
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185, 0.1996, 0.2904, 0.2488]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 11
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225, 0.1979, 0.2018, 0.1938]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 11
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189, 0.0297, 0.0224, 0.0211]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 11
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347, 0.0224, 0.0359, 0.0417]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 11
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400, 0.0508, 0.0422, 0.0565]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 11
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147, 6.6172, 4.5146, 4.9638]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 11
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465, 0.0683, 0.0527, 0.0531]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 11
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043, 3.4286, 3.1274, 4.0297]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 11
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779, 14.8741, 15.2628, 14.2340]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 11
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660, 0.2705, 0.3775, 0.4774]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 11
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900, 4.0127, 3.8670, 3.9838]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 11
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005, 0.0005, 0.0006, 0.0007]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 11
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399, 0.3270, 0.3077, 0.2514]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 11
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421, 3.1927, 1.5268, 1.1684]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 11
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682, 1.7727, 0.3389, 0.2983]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 11
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610, 2.3980, 1.6845, 1.6032]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 11
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420, 0.0909, 0.1287, 0.1233]
```
