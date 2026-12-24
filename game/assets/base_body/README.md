# The human base body

`base_body.bin` holds the near characters' head, neck and hands: the MakeHuman base mesh
(hm08) with MakeHuman's macro and head targets, posed with its default rig, fitted to our
AvatarSkeleton and simplified, by `tools/base_body/build_base_body.py`.

Source: https://github.com/makehumancommunity/makehuman, commit
a8bc2d54ff0ac92e78ff71431b1023eda42bf482, `makehuman/data/` (base mesh, targets, rig). Those
assets were released under CC0 1.0 Universal by their copyright holders (Data Collection AB,
Joel Palmius, Jonas Hauquier, September 2020): no permission, credit or payment is needed, and
commercial use is allowed. We credit them anyway. MakeHuman's program code (AGPL) is not used.

Owner direction, 2026-12-24 (CLAUDE.md hard rule 3, design bible "The human base body").
Rebuild with:

    tools/base_body/fetch_makehuman.sh /tmp/makehuman
    pip install numpy pyfqmr
    python3 tools/base_body/build_base_body.py /tmp/makehuman
