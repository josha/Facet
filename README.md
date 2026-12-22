# Facet performance

Latest: `d65ee80ee6eb18459e951820be2e91cf8e07058c` on 2026-12-22T205726Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 1.1218 | 1.1963 | 4030 | -0.5% |
| alert-present-dismiss | 2.6086 | 3.8937 | 577 | +0.4% |
| animation-interruption | 0.0306 | 0.0318 | 366 | +0.5% |
| async-image-burst | 0.0389 | 0.0414 | 461 | -0.7% |
| async-image-grid | 2.3678 | 3.3277 | 678 | +0.9% |
| collection-mutation | 0.3853 | 0.4370 | 2942 | +0.1% |
| control-motion | 0.1297 | 0.4618 | 1809 | -2.2% |
| dense-hud | 0.1644 | 0.1768 | 728 | -0.5% |
| dense-motion | 0.5531 | 0.8220 | 1583 | +0.4% |
| hud-binding-storm | 0.1700 | 0.1810 | 455 | +2.1% |
| lab-collection-churn | 0.2786 | 0.4180 | 5003 | +0.7% |
| lab-dense-scroll | 0.1897 | 0.2840 | 6100 | +3.1% |
| locale-textsize-change | 0.0230 | 0.0243 | 523 | -0.7% |
| native-scroll-drag | 0.0322 | 0.0399 | 2045 | -0.8% |
| navigation-customization | 0.0561 | 0.0650 | 3905 | +1.7% |
| picker-menu-open-close | 4.7458 | 6.6000 | 775 | -2.7% |
| picker-segmented-textsize | 0.0524 | 0.0607 | 916 | +0.1% |
| radial-menu-open-close | 3.6408 | 4.9523 | 2283 | +1.3% |
| screen-lifecycle-churn | 11.5241 | 16.8009 | 692 | +3.2% |
| scroll-focus-traversal | 0.2591 | 0.3906 | 1351 | -1.8% |
| settings-churn | 4.0095 | 5.7254 | 578 | -0.4% |
| shadow-storm | 0.0005 | 0.0005 | 2092 | -1.7% |
| stylesheet-state-churn | 0.2717 | 0.3091 | 2626 | +1.9% |
| theme-swap-assets | 3.2003 | 4.0876 | 5719 | +13.1% |
| theme-swap-flat | 1.6798 | 2.1203 | 3774 | -1.3% |
| theme-swap-metrics | 2.2751 | 2.7592 | 5532 | +2.7% |
| virtual-list-scroll | 0.1107 | 0.1710 | 4054 | +5.4% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1231 | 0.1323 | -1.4% |
| collection-mutation | 0.0086 | 0.0111 | +1.7% |
| collection-selection-update | 0.0025 | 0.0029 | -1.6% |
| hud-binding-storm | 0.2458 | 0.2565 | +0.2% |
| motion-declarative | 0.8184 | 1.0425 | -0.9% |
| motion-explicit | 0.7093 | 1.0567 | +1.3% |
| mount-ramp | 183.6535 | 203.1780 | +5.8% |
| mount-ramp-inherited | 170.2142 | 192.5599 | +1.9% |
| mounted-slice-update-storm | 0.1783 | 0.1890 | -0.5% |
| outline-measured-update | 1.2615 | 1.6914 | -0.3% |
| reserved-slot-record-update | 0.3657 | 0.4042 | -0.3% |
| settings-churn | 0.0124 | 0.0154 | -0.2% |
| sparse-update-under-load | 0.0027 | 0.0032 | -0.4% |
| table-mutation | 0.2434 | 0.3059 | +2.5% |
| table-resize-drag | 0.9131 | 1.0883 | +0.7% |
| table-sort-values | 0.7722 | 1.1076 | -1.6% |
| table-source-refresh | 0.1630 | 0.2661 | +1.4% |
| textinput-typing-storm | 0.2571 | 0.4218 | -0.7% |
| timer-readout-storm | 0.1531 | 0.8484 | +0.7% |
| zz-yardstick-cpu-after | 1.9442 | 1.9843 | -1.0% |
| zz-yardstick-cpu-before | 1.9542 | 1.9724 | +0.2% |

## Scene p50 over the last 7 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 7
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 7
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 7
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 7
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 7
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 7
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 7
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 7
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 7
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 7
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 7
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 7
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 7
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 7
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 7
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 7
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 7
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 7
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 7
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 7
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 7
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 7
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 7
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 7
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 7
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 7
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 7
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107]
```
