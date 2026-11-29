# Fixes from Mesa main, on top of the Mesa release the Mali build uses

Commits from upstream Mesa (`main`, MIT) that the release in `.cache/mesa26` does not have yet and that the panfrost
compiler path of the Metal driver uses. `mk-pan-ios.sh` and `mk-pan-host.sh` apply each one once (skipped when it is
already in the tree), in name order. Each file is upstream's `git format-patch` output, unchanged.

| Commit | What it fixes |
| --- | --- |
| ea40598a | pan/va: out-of-bounds read while propagating swizzles on pseudo instructions (Valhall optimiser) |
| e3b2cefc | panfrost/bi: 8-bit extract without bi_alu_src_index on the index source |
| 9c988b2d | pan/nir: FP16 image stores (write_imageh) |
| 555d65ac | panfrost: load_num_subgroups for a variable workgroup size |

Drop a file here once the Mesa release in use contains it.
