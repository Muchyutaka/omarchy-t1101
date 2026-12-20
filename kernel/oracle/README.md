# T1101 module ABI oracle

The repository does not publish vendor `.ko` files or proprietary stock partitions.

GitHub Actions should provide the stock module oracle only in private CI storage or by copying
read-only modules from the device. The public build verifies against Google's CI `vmlinux.symvers`
and `abi_symbollist` artifacts.
