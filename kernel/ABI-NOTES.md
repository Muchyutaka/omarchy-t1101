# T1101 GKI ABI notes

- Stock kernel: Google GKI `5.10.237`, build `14119954`, branch
  `common-android12-5.10-2025-06`, common commit `f82f7360927ec011a4510c0e503d1aafd6d10df9`,
  clang `r416183b` (12.0.5).
- The stock `Image` is byte-identical to the CI artifact (`sha256 613741de...c2715fbb`).
- Additions in `kernel/omarchy-t1101.config` (`DEVTMPFS`, `DEVTMPFS_MOUNT`, `FHANDLE`,
  `AUTOFS_FS`, `VT`, `PID_NS`, `USER_NS`) were checked against CI `vmlinux.symvers` and leave
  every exported CRC unchanged.
- `kernel/oracle/vendor-symbol-crcs.txt` was generated from all 407 stock vendor modules
  (stage-0 vendor ramdisk + `vendor_dlkm`, not published). 2336 vmlinux-imported symbols;
  `check-oracle.py` requires every one to match.

## Build-resource reductions that preserve ABI

- `CONFIG_DEBUG_INFO` is disabled (DWARF generation is the main memory cost of the full-LTO
  link on a 16 GB runner). Debug info does not affect code generation, symbol CRCs or module
  loading.
- **Do not disable KASAN.** Disabling `CONFIG_KASAN` (stock uses `KASAN_HW_TAGS`) changes the
  CRCs of 16 exported slab/memcg symbols: `kmem_cache_alloc`, `kmem_cache_free`,
  `get_each_object_track`, `kmem_cache_create_usercopy`, `memory_cgrp_subsys`,
  `page_to_lruvec`, `__mod_lruvec_state`, `mem_cgroup_from_id`, `kmalloc_caches`,
  `mem_cgroup_update_lru_size`, `kmem_cache_alloc_trace`, `get_mem_cgroup_from_mm`,
  `root_mem_cgroup`, `kmem_cache_create`, `kmem_cache_destroy`, `get_slabinfo`. Even though
  the current vendor oracle imports none of them, keeping KASAN preserves the full stock ABI
  and `abicmp.py` requires 0 changed symbols.
- Full LTO (`LTO_CLANG_FULL`), CFI (`CFI_CLANG`) and `MODVERSIONS` stay on.
