# December Ladybird ports across eight local workloads

The control used the V implementation at the prior remote master
`03efd30d5`. The shared candidate was `6f8be3bba`, including the
[mask optimization](../GG_MIGRATION.md#constant-source-over-masks-on-the-cpu).
Both used the same production C compiler (SHA-256
`6ed5baa0445c1e76867fbed14b5c5d4597e2183c0c2dc7bd8a7907639368ebe5`)
with 33 parallel units and identical native libraries.

We ran two rounds of seven paired launches per workload, reversing
workload order in the second round and alternating which build ran first.
The shadow grid rose in both rounds and Pikabu changed direction by
three percentage points. Both received 14 additional pairs. The pooled
medians below include all attempts. Positive changes mean more observed
instructions. Round percentages compare separate medians.

| Local fixture | Pairs | Control | Candidate | Change | Round 1 | Round 2 | Follow-up |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| hacker-news-item-50231722-complete | 14 | 3,435,093,801.0 | 3,429,628,333.5 | -0.16% | +0.03% | -0.20% | — |
| pikabu-shadow-picture-tiles | 28 | 1,077,712,865.5 | 1,080,878,477.5 | +0.29% | -0.34% | +2.68% | -0.34% |
| stackoverflow-clamped-excerpts | 14 | 962,765,968.5 | 961,892,432.5 | -0.09% | +0.31% | -0.63% | — |
| engadget-webp-icc | 14 | 1,310,490,087.0 | 1,310,779,685.5 | +0.02% | -0.52% | +0.98% | — |
| discord-background-paint-rect | 14 | 1,317,932,935.5 | 1,320,442,359.0 | +0.19% | +0.49% | -0.35% | — |
| calc-flex-card-boundaries | 14 | 1,114,508,351.5 | 1,117,474,841.0 | +0.27% | +0.55% | -0.11% | — |
| shadow-raster-grid | 28 | 1,068,946,989.0 | 1,071,162,396.0 | +0.21% | +0.84% | +0.25% | -0.72% |
| scroll-raster-content-damage | 14 | 1,782,397,204.5 | 1,589,878,679.0 | -10.80% | -10.58% | -11.37% | — |

The raster damage workload fell in all 14 pairs. The other fixtures
showed overlapping counts under variable load on the 18-CPU host.
The measurements cannot rule out small regressions. Every fixture had
one document PNG hash across all runs. These are frozen inputs, including
one complete Hacker News thread and smaller rendering cases. They do
not measure live pages or scrolling throughput.

Each launch used a fresh profile and cache with OS caches retained.
The memory guard ran the following driver once per launch with a unique
output prefix, the corresponding executable and each runtime dylib.
All guards and all 280 launches exited zero. Process-tree hardware
counts from startup through capture, PNG encoding and process exit are
lower bounds. Every root had a final sample.

```sh
python3 tools/measure_browser_instructions.py --engine vox --binary "$binary" \
  --url "$fixture" --width 800 --height 600 --settle-seconds 1 --repeat 1 \
  --output "$prefix" "${runtime_library_args[@]}"
```

<details>
<summary>Document PNG SHA-256 and instruction counts in pair order</summary>

```text
hacker-news-item-50231722-complete  31b85a35596d2e87a89b34ce68fd9a24fb74bb67d1191fdfeffd890313f08ec0
Control    3467431329 3452881841 3499625225 3420318732 3430246188 3447201556 3441860437 3424091482 3479750362 3430007351 3427265434 3434169794 3436017808 3416591797
Candidate  3787487560 3474058945 3448218072 3426944183 3444044140 3420416970 3460544789 3431919939 3409743791 3423031285 3427398040 3414070609 3431858627 3420526263

pikabu-shadow-picture-tiles  2ffc29154968b92514fb25f96ce38a271d608fe598b050b31438419f4aa8d9a1
Control    1062869868 1082356679 1079372942 1029385864 1075231181 1070991437 1076052789 1010723795 1013944730 1062682468 1084135565 1088155858 1092403515 1050121872 1091524472 1087797744 1058167298 1073544279 1085816923 1081156226 1101062293 1070728150 1088228084 1053405322 1112664260 1110686078 1086868669 1073695836
Candidate  1080712260 1071466136 1055229750 1075377813 1053992489 1071604478 1092794621 1025840544 1075919311 1051581927 1096865373 1099051211 1108503621 1091175059 1081942898 1053146227 1093661574 1081044695 1130509507 1069601118 1088868607 1069770178 1044037993 1116086910 1091864977 1083327904 1068495637 1129288078

stackoverflow-clamped-excerpts  4364b6b77756cafef48265c0347123457a6e3d2c3f3bf485803e3b5ee60784c9
Control    955994644 969887578 959175990 973534661 961913951 969358631 954424370 938054641 964430607 958752566 972003735 958472208 977200808 963617986
Candidate  964868248 973910473 958916617 953536730 1001974991 982683787 946505410 993285644 965954893 950859017 937927506 1009376822 954030374 957575653

engadget-webp-icc  1d3464e51360faacf265a7e17c5c5be918dfe215bc0801c41f548057f085dca1
Control    1365955547 1318953635 1303064319 1298244713 1318879531 1314487087 1288508697 1316543595 1297396592 1304959685 1321835906 1299867584 1306493087 1316695975
Candidate  1309381058 1304694690 1307298065 1312178313 1307689466 1271244137 1313495096 1319321398 1325234644 1318915163 1296306405 1303330271 1327779369 1331519037

discord-background-paint-rect  d177c039411a8cd448ed067790afdd9fd34c7f71a6b0b1277fba9efa33e73210
Control    1317194871 1317946889 1327940658 1300757493 1319883687 1307559429 1295585136 1322769625 1302765292 1317918982 1262946128 1319540107 1320176945 1327898800
Candidate  1336182046 1303805305 1323623662 1350944017 1370289549 1287106218 1317261056 1328578867 1301198142 1338358934 1249133807 1335731993 1300243772 1314869165

calc-flex-card-boundaries  db4bc5a2b9a57d0a76901945fa9f32d7c05fb74745c9759ac9d094c84f6cbedb
Control    1096150832 1151062284 1141985394 1124203352 1086690600 1107920014 1119586431 1115546961 1086806718 1103917007 1128321850 1132286903 1111338062 1113469742
Candidate  1129644518 1113853756 1107699156 1125730858 1076601095 1139074210 1137749619 1143230273 1112267554 1039302640 1121095926 1077341964 1104793939 1151067334

shadow-raster-grid  8905d7d53c787f7220e00b943edd28269258fd39952333417c2874e5e62b9ebb
Control    1061748805 1050501453 1045031206 1057059437 1061965949 1062276881 1075653404 1059195711 1068536621 1074421809 1077168143 1087308583 1093360473 1069357357 1096657277 1059516453 1061648792 1087742550 1111716071 1074910551 1113417181 1075451632 1051603766 1109672698 1059764992 1062733308 1064685934 1080625324
Candidate  1070649102 1084106016 1047139305 1068094942 1083669014 1070388811 1081669438 1088956072 1077117258 1080277378 1056412910 1072816010 1078533920 1073500938 1066628483 1107872448 1068158407 1064368813 1060200113 1071675690 1073752859 1069199925 1081057661 1062278719 1061750995 1051962624 1053141927 1093389678

scroll-raster-content-damage  654184406cd34d5e39dcfc1df6be2b5e16083d5b6d9bbafff6b6f8310152c8f1
Control    1783643064 1788963715 1785722098 1780639568 1794071800 1776501046 1780474099 1826087325 1794094807 1781151345 1800374910 1777751535 1777516108 1768352587
Candidate  1595790830 1594864748 1584892610 1607670219 1561078512 1576213585 1597648924 1602212930 1578661670 1566365117 1572253619 1595521023 1596210566 1542852772

```

</details>

<details>
<summary>Input SHA-256 values and round start times with host load averages</summary>

```text
04bfd8b86c3a9098e4e4a8428e65142e4144d5f8184d66b802b26243baf19c07  Tests/Browser/Brave/input/hacker-news-item-50231722-complete.html
257132cf2b9247750f1cb87abd8cff0abf72de233a7cfee8efa8d77ae529d36a  Tests/Browser/Brave/input/pikabu-shadow-picture-tiles.html
d7e0c24880e800d36993d205a7102820b657b3c8a4708d6587866ac01145b2d2  Tests/Browser/Brave/input/stackoverflow-clamped-excerpts.html
fbd348f19cb9d220b6b5ce7a4989d725160520afb6feb132e45029c343c8a687  Tests/Browser/Brave/input/engadget-webp-icc.html
e9d43288aac0491e9829c20a0e1675cf40d978547ea37ab171cb04acf3f6ca84  Tests/Browser/Brave/input/discord-background-paint-rect.html
52edc02d2c2d746cefe2b5811aeaf6df8727e28a635eb7949677ccd10997a426  Tests/Browser/Brave/input/calc-flex-card-boundaries.html
edbc5f64838673240f5c173cacdbcc66963158053a14b9506fd8adaba55bff4f  Tests/Browser/Brave/input/shadow-raster-grid.html
0a72ce70f01235c7dd0b7c47123550c6eee49e9e2b5fad5f1dec8bfd18e38663  Tests/Browser/scroll-raster-content-damage.html
6d396dbbde66eb5a3c9c768279c5dc4a6fed94e5c31bc9aa0d01f4aa8398c6c1  tools/measure_browser_instructions.py
3e155f895282e786a1a3c540eba727b4f04865eccbdad5dac17b3c2e184a5bd8  Tests/Browser/Brave/input/hacker-news-item-50231722/triangle.svg
e1b6622b6ea15f1f48dfda6e720265cd426981d2a7ae1f9d7ddeb8409897c6ff  Tests/Browser/Brave/input/hacker-news-item-50231722/y18.svg
de4722818cb6e7859a4287ba956bf04973a63ca97318f6d4c4f44d55e7d454b5  Tests/Browser/Brave/input/hacker-news-item-50231722/news.css
2dfe28cbdb83f01c940de6a88ab86200154fd772d568035ac568664e52068363  Tests/Browser/Brave/input/hacker-news-item-50231722/s.gif
c3c231af11885ae8613db247ddc6d3d9689ab6f4b2b859f7fb88bbadd872f10c  Build/perf46/control/Vox.app/Contents/MacOS/Vox
d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8  Build/perf46/control/Vox.app/Contents/MacOS/libVoxSnapshotDeflate.dylib
1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9  Build/perf46/control/Vox.app/Contents/MacOS/libVoxAVIF.dylib
e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9  Build/perf46/control/Vox.app/Contents/MacOS/libVoxLaunch.dylib
0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650  Build/perf46/control/Vox.app/Contents/MacOS/libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib
d63696079dbd74c8b109fe796c48b4e0a5f00839157b3816fcd1f1bc2f68b742  Build/v/Vox.app/Contents/MacOS/Vox
d85c2787836c97ba7ed21d9aa474162372bbe5cf5e3cd0ec913933f539e007b8  Build/v/Vox.app/Contents/MacOS/libVoxSnapshotDeflate.dylib
1e1c57aaeb1bb9fb7cba22dafbfd6bb8d580ff569cf4a31c435594dd3d7ab6b9  Build/v/Vox.app/Contents/MacOS/libVoxAVIF.dylib
e22a7baf9cb43f03f61a07bf88bc42ad91b348e0371584f6851286c2c3c9eaa9  Build/v/Vox.app/Contents/MacOS/libVoxLaunch.dylib
0de144106387a3e22ad307c57e10db3d10102d8b0cc7c8eb01b29fa53d9ee650  Build/v/Vox.app/Contents/MacOS/libjs-bulk-runner-ed211b7fe4527af07de3fdaa722fbf4ee12a53eadcbccf998b98cdd79df8f916.dylib
Tests/Browser/Brave/input/hacker-news-item-50231722-complete.html Tue Dec 29 13:10:30 2026 (68.6806640625, 47.43701171875, 31.10986328125)
Tests/Browser/Brave/input/pikabu-shadow-picture-tiles.html Tue Dec 29 13:11:05 2026 (62.8837890625, 48.576171875, 32.19580078125)
Tests/Browser/Brave/input/stackoverflow-clamped-excerpts.html Tue Dec 29 13:11:33 2026 (58.2138671875, 48.6044921875, 32.76025390625)
Tests/Browser/Brave/input/engadget-webp-icc.html Tue Dec 29 13:12:00 2026 (48.107421875, 46.9580078125, 32.6220703125)
Tests/Browser/Brave/input/discord-background-paint-rect.html Tue Dec 29 13:12:30 2026 (44.90185546875, 46.30224609375, 32.88134765625)
Tests/Browser/Brave/input/calc-flex-card-boundaries.html Tue Dec 29 13:12:59 2026 (41.5791015625, 45.37451171875, 33.01025390625)
Tests/Browser/Brave/input/shadow-raster-grid.html Tue Dec 29 13:13:29 2026 (39.30078125, 44.55029296875, 33.14404296875)
Tests/Browser/scroll-raster-content-damage.html Tue Dec 29 13:13:57 2026 (36.98974609375, 43.53662109375, 33.10498046875)
Tests/Browser/scroll-raster-content-damage.html Tue Dec 29 13:14:35 2026 (37.9560546875, 42.9013671875, 33.34716796875)
Tests/Browser/Brave/input/shadow-raster-grid.html Tue Dec 29 13:15:09 2026 (50.52734375, 45.53515625, 34.6943359375)
Tests/Browser/Brave/input/calc-flex-card-boundaries.html Tue Dec 29 13:15:40 2026 (52.158203125, 46.60888671875, 35.47021484375)
Tests/Browser/Brave/input/discord-background-paint-rect.html Tue Dec 29 13:16:15 2026 (56.7861328125, 48.375, 36.5615234375)
Tests/Browser/Brave/input/engadget-webp-icc.html Tue Dec 29 13:16:48 2026 (58.43212890625, 49.5166015625, 37.38037109375)
Tests/Browser/Brave/input/stackoverflow-clamped-excerpts.html Tue Dec 29 13:17:14 2026 (46.25048828125, 47.41064453125, 37.0361328125)
Tests/Browser/Brave/input/pikabu-shadow-picture-tiles.html Tue Dec 29 13:17:39 2026 (41.236328125, 46.177734375, 36.89404296875)
Tests/Browser/Brave/input/hacker-news-item-50231722-complete.html Tue Dec 29 13:18:07 2026 (37.939453125, 45.09521484375, 36.77783203125)
Tests/Browser/Brave/input/shadow-raster-grid.html Tue Dec 29 13:18:50 2026 (33.49853515625, 42.89794921875, 36.39306640625)
Tests/Browser/Brave/input/pikabu-shadow-picture-tiles.html Tue Dec 29 13:19:43 2026 (31.67822265625, 41.04931640625, 36.08447265625)
```

</details>
