# Vendored Swiss Ephemeris

Swiss Ephemeris by Astrodienst AG, used under the GNU Affero General Public License (see `LICENSE`
and `agpl-3.0.txt` in this folder), the same licence as Astrohaze.

| | |
|---|---|
| Upstream | https://github.com/aloistr/swisseph |
| Release | 2.10.04, tag `v2.10.04` |
| Commit | `06678c788c5e944fae05c808113d55b88ece3733` |

## Rules

- These files are upstream's bytes, unchanged. Never edit them by hand.
- To update, replace the files wholesale from a new upstream tag, check each one against
  upstream's git blob SHA (`git hash-object <file>`), and update this list in the same commit.
- `vendor/swisseph/` holds only what the shared library needs: the 9 sources of upstream's
  `SWEOBJ` and the headers they include (`cc -MM`), plus the licence files. `rake swisseph:build`
  compiles them.
- `vendor/ephe/` holds the planet, Moon and main-asteroid files for 1800–2400 (rebuilt by
  upstream from JPL DE441 in April 2026). Outside those years Swiss Ephemeris falls back to its
  built-in Moshier ephemeris.

## Files and git blob SHAs

```
b6f68752cdb15969a8d5e769b0c2ebe4de7c63b9  vendor/swisseph/LICENSE
be3f7b28e564e7dd05eaf59d64adba1a4065ac0e  vendor/swisseph/agpl-3.0.txt
e3bc757456bb0c956063d1b4475f0466486eb38f  vendor/swisseph/swecl.c
b31d7274201e7000e3978f3ade3d12eb23a45922  vendor/swisseph/swedate.c
290bb4d82b887eb02f19dc44297c5d27b1e9c994  vendor/swisseph/swehel.c
a210f6948164d9d36b54c0e6e3fe3295ba11e4c6  vendor/swisseph/swehouse.c
8fb5823132f1de7538798ed95dccbccbac6cf7db  vendor/swisseph/swehouse.h
6eb5dcb053b49ed00ed23119d0bb7b4e4c342617  vendor/swisseph/swejpl.c
f3c196b4d537455e50b90b3099821b321328c7a7  vendor/swisseph/swejpl.h
dcddb1dff66877c9880e0ee526dad307d755adb5  vendor/swisseph/swemmoon.c
f0ec8efab0b407cdbe8f0cf693e65b0a295e0e4e  vendor/swisseph/swemplan.c
6a1b9a5b5ab6745b8e8cdf0a5173691890cf056a  vendor/swisseph/swemptab.h
c7907b81cd1d75bb7e058360e64f81263b9a16f2  vendor/swisseph/swenut2000a.h
cd36c6b3dd1dfbd61d72227f382cebfaf9722c8d  vendor/swisseph/sweodef.h
ff1664c2fcde2f45c360a61e4d35691a2e27bca1  vendor/swisseph/sweph.c
dc46640e24ac3ba3e53eb135e74d294c54672213  vendor/swisseph/sweph.h
6c5baff92c64c64da6447c7b8044efe6ffd1480e  vendor/swisseph/swephexp.h
04cbecff2932112d14f8af6fea3c5aa7c1cb495b  vendor/swisseph/swephlib.c
fc944536fd7d3c9fa5301803bd96ed59d07d6ad0  vendor/swisseph/swephlib.h
7c7283e878b8138054a17a90693fd277c5834559  vendor/ephe/seas_18.se1
5427d9f885fd6cb9489584ade37e52c6abb4d407  vendor/ephe/semo_18.se1
7a804636f93bd9d8bb78816eb07c68f87262e754  vendor/ephe/sepl_18.se1
```
