# Facet performance

Latest: `5ea5e7734e8cd25ea712a29cb0ff65d6258ae890` on 2026-12-30T143053Z, measured on the CI Ubuntu runner by the paired performance shards.
Times are milliseconds per frame or operation: the median over paired rounds of each round's p50 and p95.
Retained heap is the scene's mounted retained Luau heap. Change compares the p50 with the previous main commit measured in the same paired shard, on the same runner.

| Scene | p50 ms | p95 ms | Retained KiB | Change |
| --- | ---: | ---: | ---: | ---: |
| adaptive-navigation-images | 0.9003 | 0.9225 | 3114 | +1.8% |
| alert-present-dismiss | 2.6428 | 3.4017 | 570 | -1.7% |
| animation-interruption | 0.0183 | 0.0187 | 372 | +0.2% |
| async-image-burst | 0.0398 | 0.0430 | 438 | -0.6% |
| async-image-grid | 1.7068 | 2.1683 | 599 | -0.6% |
| collection-mutation | 0.3352 | 0.3586 | 2270 | -0.7% |
| control-motion | 0.1648 | 0.6059 | 1456 | +0.5% |
| dense-hud | 0.1451 | 0.1567 | 608 | +0.4% |
| dense-motion | 0.6140 | 0.7986 | 1293 | +7.8% |
| hud-binding-storm | 0.1510 | 0.1590 | 462 | +2.0% |
| lab-collection-churn | 0.2677 | 0.4078 | 4019 | +17.4% |
| lab-dense-scroll | 0.1491 | 0.1802 | 4936 | +15.3% |
| locale-textsize-change | 0.0193 | 0.0201 | 480 | +0.2% |
| native-scroll-drag | 0.0266 | 0.0287 | 1615 | +0.0% |
| navigation-customization | 0.0561 | 0.0635 | 3015 | -1.4% |
| picker-menu-open-close | 4.9058 | 7.3167 | 717 | -1.2% |
| picker-segmented-textsize | 0.0424 | 0.0464 | 859 | -6.8% |
| radial-menu-open-close | 3.4232 | 4.3089 | 2031 | -17.3% |
| screen-lifecycle-churn | 15.3571 | 20.2336 | 618 | +0.6% |
| scroll-focus-traversal | 0.2765 | 0.4004 | 1209 | -2.5% |
| settings-churn | 4.0732 | 5.2926 | 439 | -1.8% |
| shadow-storm | 0.0005 | 0.0005 | 1426 | -2.0% |
| stylesheet-state-churn | 0.3004 | 0.3193 | 2038 | -0.3% |
| theme-swap-assets | 1.6016 | 1.7294 | 4553 | +0.8% |
| theme-swap-flat | 0.3554 | 0.3770 | 3316 | -1.0% |
| theme-swap-metrics | 1.1850 | 1.2313 | 4464 | +1.0% |
| virtual-list-scroll | 0.0923 | 0.1324 | 3311 | +3.6% |

| Microbenchmark | p50 ms | p95 ms | Change |
| --- | ---: | ---: | ---: |
| billboard-nameplate-storm | 0.1306 | 0.1371 | +0.6% |
| collection-mutation | 0.0059 | 0.0079 | -1.7% |
| collection-selection-update | 0.0023 | 0.0029 | -0.5% |
| hud-binding-storm | 0.2086 | 0.2209 | +3.1% |
| motion-declarative | 0.7692 | 1.0049 | -1.2% |
| motion-explicit | 0.7760 | 1.0138 | +0.5% |
| mount-ramp | 163.3961 | 180.7575 | -4.0% |
| mount-ramp-inherited | 144.0645 | 158.5379 | -2.7% |
| mounted-slice-update-storm | 0.1965 | 0.2056 | +0.3% |
| outline-measured-update | 0.8761 | 1.2885 | -0.1% |
| reserved-slot-record-update | 0.3662 | 0.4008 | +2.5% |
| settings-churn | 0.0131 | 0.0174 | +14.5% |
| sparse-update-under-load | 0.0022 | 0.0023 | +0.0% |
| table-mutation | 0.3399 | 0.4146 | +3.9% |
| table-resize-drag | 0.9062 | 1.0988 | +0.7% |
| table-sort-values | 0.8276 | 1.0001 | +3.8% |
| table-source-refresh | 0.2109 | 0.3488 | -0.5% |
| textinput-typing-storm | 0.1736 | 0.3278 | +0.9% |
| timer-readout-storm | 0.1354 | 0.8011 | +3.3% |
| zz-yardstick-cpu-after | 1.9750 | 2.0190 | -0.3% |
| zz-yardstick-cpu-before | 2.0263 | 2.2907 | -6.5% |

## Scene p50 over the last 21 main commits

```mermaid
xychart-beta
    title "adaptive-navigation-images (p50 ms)"
    x-axis 1 --> 21
    line [0.7259, 0.7706, 0.9891, 1.1322, 0.9545, 0.6912, 1.1218, 1.1205, 1.1344, 0.9948, 1.0386, 0.7180, 0.9431, 0.6951, 0.9662, 0.9296, 0.9693, 0.7646, 0.8556, 0.9596, 0.9003]
```

```mermaid
xychart-beta
    title "alert-present-dismiss (p50 ms)"
    x-axis 1 --> 21
    line [2.3518, 2.8416, 3.5572, 3.3749, 2.6387, 2.6725, 2.6086, 3.5431, 2.1583, 3.0361, 2.7834, 3.6174, 3.5307, 3.6646, 3.7243, 2.7714, 2.7148, 2.5225, 2.4230, 2.7197, 2.6428]
```

```mermaid
xychart-beta
    title "animation-interruption (p50 ms)"
    x-axis 1 --> 21
    line [0.0219, 0.0193, 0.0188, 0.0193, 0.0190, 0.0268, 0.0306, 0.0181, 0.0300, 0.0396, 0.0351, 0.0252, 0.0279, 0.0221, 0.0356, 0.0253, 0.0334, 0.0353, 0.0355, 0.0257, 0.0183]
```

```mermaid
xychart-beta
    title "async-image-burst (p50 ms)"
    x-axis 1 --> 21
    line [0.0319, 0.0336, 0.0404, 0.0343, 0.0428, 0.0280, 0.0389, 0.0284, 0.0356, 0.0305, 0.0406, 0.0408, 0.0401, 0.0362, 0.0403, 0.0243, 0.0365, 0.0306, 0.0422, 0.0368, 0.0398]
```

```mermaid
xychart-beta
    title "async-image-grid (p50 ms)"
    x-axis 1 --> 21
    line [1.6604, 1.6230, 1.6766, 1.6570, 1.6281, 1.7507, 2.3678, 1.5520, 2.3090, 2.5885, 2.4825, 1.6884, 1.7954, 1.7333, 2.4810, 1.7143, 2.4928, 2.5002, 2.4730, 1.6991, 1.7068]
```

```mermaid
xychart-beta
    title "collection-mutation (p50 ms)"
    x-axis 1 --> 21
    line [0.2725, 0.2741, 0.3841, 0.2744, 0.3493, 0.2746, 0.3853, 0.2776, 0.3436, 0.2766, 0.3534, 0.3545, 0.3463, 0.2635, 0.3530, 0.2271, 0.2564, 0.2647, 0.3681, 0.3278, 0.3352]
```

```mermaid
xychart-beta
    title "control-motion (p50 ms)"
    x-axis 1 --> 21
    line [0.1327, 0.1288, 0.1137, 0.1130, 0.1120, 0.1090, 0.1297, 0.1845, 0.1680, 0.1678, 0.1220, 0.1213, 0.1219, 0.1254, 0.1217, 0.1395, 0.1568, 0.1245, 0.1798, 0.1219, 0.1648]
```

```mermaid
xychart-beta
    title "dense-hud (p50 ms)"
    x-axis 1 --> 21
    line [0.0867, 0.1119, 0.1461, 0.1654, 0.1385, 0.0871, 0.1644, 0.1646, 0.1651, 0.1553, 0.1546, 0.1111, 0.1452, 0.0859, 0.1395, 0.1446, 0.1388, 0.1148, 0.1059, 0.1403, 0.1451]
```

```mermaid
xychart-beta
    title "dense-motion (p50 ms)"
    x-axis 1 --> 21
    line [0.6619, 0.7461, 0.7794, 0.7706, 0.7955, 0.7452, 0.5531, 0.5105, 0.7510, 0.5516, 0.5862, 0.8116, 0.7665, 0.8351, 0.5067, 0.5891, 0.8296, 0.5925, 0.8295, 0.5068, 0.6140]
```

```mermaid
xychart-beta
    title "hud-binding-storm (p50 ms)"
    x-axis 1 --> 21
    line [0.1962, 0.1807, 0.1341, 0.2079, 0.1775, 0.1921, 0.1700, 0.1800, 0.1814, 0.2493, 0.2242, 0.1289, 0.1946, 0.2255, 0.1949, 0.1643, 0.2300, 0.2240, 0.1970, 0.1601, 0.1510]
```

```mermaid
xychart-beta
    title "lab-collection-churn (p50 ms)"
    x-axis 1 --> 21
    line [0.2183, 0.2117, 0.3675, 0.3615, 0.2772, 0.2403, 0.2786, 0.3185, 0.1996, 0.2904, 0.2488, 0.3247, 0.3137, 0.3744, 0.3741, 0.2846, 0.2820, 0.2197, 0.2170, 0.2421, 0.2677]
```

```mermaid
xychart-beta
    title "lab-dense-scroll (p50 ms)"
    x-axis 1 --> 21
    line [0.1334, 0.1283, 0.1493, 0.1213, 0.1432, 0.1534, 0.1897, 0.1225, 0.1979, 0.2018, 0.1938, 0.1520, 0.1692, 0.1531, 0.2001, 0.1682, 0.1964, 0.1954, 0.1916, 0.1542, 0.1491]
```

```mermaid
xychart-beta
    title "locale-textsize-change (p50 ms)"
    x-axis 1 --> 21
    line [0.0250, 0.0297, 0.0372, 0.0373, 0.0379, 0.0284, 0.0230, 0.0189, 0.0297, 0.0224, 0.0211, 0.0356, 0.0271, 0.0350, 0.0168, 0.0213, 0.0345, 0.0215, 0.0354, 0.0175, 0.0193]
```

```mermaid
xychart-beta
    title "native-scroll-drag (p50 ms)"
    x-axis 1 --> 21
    line [0.0374, 0.0248, 0.0441, 0.0413, 0.0324, 0.0269, 0.0322, 0.0347, 0.0224, 0.0359, 0.0417, 0.0354, 0.0485, 0.0392, 0.0398, 0.0353, 0.0323, 0.0259, 0.0235, 0.0369, 0.0266]
```

```mermaid
xychart-beta
    title "navigation-customization (p50 ms)"
    x-axis 1 --> 21
    line [0.0340, 0.0347, 0.0563, 0.0347, 0.0445, 0.0398, 0.0561, 0.0400, 0.0508, 0.0422, 0.0565, 0.0593, 0.0557, 0.0369, 0.0599, 0.0346, 0.0367, 0.0442, 0.0611, 0.0554, 0.0561]
```

```mermaid
xychart-beta
    title "picker-menu-open-close (p50 ms)"
    x-axis 1 --> 21
    line [4.8845, 6.5087, 6.4525, 6.3602, 6.5878, 6.4210, 4.7458, 4.4147, 6.6172, 4.5146, 4.9638, 6.3823, 6.5958, 6.5493, 4.3239, 5.0243, 6.4701, 4.9827, 6.5440, 4.3310, 4.9058]
```

```mermaid
xychart-beta
    title "picker-segmented-textsize (p50 ms)"
    x-axis 1 --> 21
    line [0.0491, 0.0690, 0.0807, 0.0806, 0.0799, 0.0667, 0.0524, 0.0465, 0.0683, 0.0527, 0.0531, 0.0786, 0.0679, 0.0785, 0.0441, 0.0529, 0.0790, 0.0526, 0.0798, 0.0450, 0.0424]
```

```mermaid
xychart-beta
    title "radial-menu-open-close (p50 ms)"
    x-axis 1 --> 21
    line [2.5672, 2.6431, 3.7256, 2.7882, 3.3709, 2.7107, 3.6408, 2.7043, 3.4286, 3.1274, 4.0297, 4.0027, 3.9781, 3.2632, 4.0393, 2.6919, 3.2888, 3.0888, 4.2079, 3.9143, 3.4232]
```

```mermaid
xychart-beta
    title "screen-lifecycle-churn (p50 ms)"
    x-axis 1 --> 21
    line [15.5164, 11.1770, 12.3192, 9.4119, 9.3454, 15.4508, 11.5241, 11.0779, 14.8741, 15.2628, 14.2340, 15.1094, 10.8923, 10.2968, 10.0591, 14.8841, 15.1723, 15.2322, 15.0064, 11.2660, 15.3571]
```

```mermaid
xychart-beta
    title "scroll-focus-traversal (p50 ms)"
    x-axis 1 --> 21
    line [0.3050, 0.2715, 0.2287, 0.3141, 0.2692, 0.2999, 0.2591, 0.2660, 0.2705, 0.3775, 0.4774, 0.2414, 0.3217, 0.4781, 0.3235, 0.3073, 0.4833, 0.4725, 0.3209, 0.2829, 0.2765]
```

```mermaid
xychart-beta
    title "settings-churn (p50 ms)"
    x-axis 1 --> 21
    line [2.5189, 2.7683, 3.8030, 4.0136, 3.6344, 2.4153, 4.0095, 3.9900, 4.0127, 3.8670, 3.9838, 2.8082, 3.5761, 2.5383, 3.8247, 3.5803, 3.8159, 2.9273, 3.0798, 3.8123, 4.0732]
```

```mermaid
xychart-beta
    title "shadow-storm (p50 ms)"
    x-axis 1 --> 21
    line [0.0006, 0.0005, 0.0004, 0.0006, 0.0005, 0.0005, 0.0005, 0.0005, 0.0005, 0.0006, 0.0007, 0.0004, 0.0006, 0.0007, 0.0006, 0.0005, 0.0007, 0.0007, 0.0006, 0.0005, 0.0005]
```

```mermaid
xychart-beta
    title "stylesheet-state-churn (p50 ms)"
    x-axis 1 --> 21
    line [0.2586, 0.2505, 0.2179, 0.2240, 0.2297, 0.1961, 0.2717, 0.3399, 0.3270, 0.3077, 0.2514, 0.2425, 0.2531, 0.2434, 0.2507, 0.2697, 0.3118, 0.2404, 0.3418, 0.2499, 0.3004]
```

```mermaid
xychart-beta
    title "theme-swap-assets (p50 ms)"
    x-axis 1 --> 21
    line [2.5680, 2.6663, 2.1646, 2.1255, 2.1048, 1.9731, 3.2003, 3.3421, 3.1927, 1.5268, 1.1684, 1.1583, 1.1710, 1.1460, 1.1707, 1.3064, 1.5090, 1.1288, 1.5430, 1.1860, 1.6016]
```

```mermaid
xychart-beta
    title "theme-swap-flat (p50 ms)"
    x-axis 1 --> 21
    line [1.6435, 1.6561, 1.2097, 1.1979, 1.1698, 1.1477, 1.6798, 2.0682, 1.7727, 0.3389, 0.2983, 0.2985, 0.2968, 0.2541, 0.2971, 0.2794, 0.3808, 0.2527, 0.3864, 0.2949, 0.3554]
```

```mermaid
xychart-beta
    title "theme-swap-metrics (p50 ms)"
    x-axis 1 --> 21
    line [2.4922, 2.3472, 1.8281, 2.6795, 2.3553, 2.5613, 2.2751, 2.3610, 2.3980, 1.6845, 1.6032, 0.9713, 1.3453, 1.6255, 1.3148, 1.2361, 1.6423, 1.5915, 1.3490, 1.2556, 1.1850]
```

```mermaid
xychart-beta
    title "virtual-list-scroll (p50 ms)"
    x-axis 1 --> 21
    line [0.1128, 0.1082, 0.1539, 0.1469, 0.1111, 0.1164, 0.1107, 0.1420, 0.0909, 0.1287, 0.1233, 0.1561, 0.1486, 0.1593, 0.1662, 0.1104, 0.1122, 0.1148, 0.1024, 0.1154, 0.0923]
```
