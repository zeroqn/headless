# Headless prebuilt Nix flake

This repository builds and publishes the prebuilt Nix package outputs below; ELYTerminal is repackaged from its own upstream release asset.

- The `headless` branch of [`zeroqn/niri`](https://github.com/zeroqn/niri/tree/headless).
- ELYTerminal `0.2.10` ([ELY-Open-Source/ELYTerminal](https://github.com/ELY-Open-Source/ELYTerminal/releases/tag/v0.2.10)), repackaged from the upstream `x86_64-linux` release tarball: this repository does not build it.
- Standard and CUDA-enabled Sunshine from the pinned source in `sunshine/source-package.nix`, carrying two local patches for the client microphone:
  - `sunshine/sunshine-mic-common.patch` — microphone stream constants for `third-party/moonlight-common-c` (`SS_ENC_MICROPHONE`, `MIC_PACKET_*`). **Drop it** once the pinned submodule defines those constants itself.
  - `sunshine/sunshine-mic.patch` — the microphone RTSP stream, per-client Opus decode and mixing, and the PipeWire virtual microphone (`sunshine-mic`). It also carries `strip_over_padding()` in `src/stream.cpp`: a shim that removes a second padding layer from microphone payloads, because OpenSSL builds of the forked `moonlight-common-c` pad twice (`src/MicrophoneStream.c`, `sendMicrophoneOpusData()` passes `CIPHER_FLAG_FINISH` together with `CIPHER_FLAG_PAD_TO_BLOCK_SIZE`, a combination `PlatformCrypto.h` forbids; the PSA backend pads only once). **Remove the shim, its function and its call site** once moonlight-harmony's pinned `nativelib/src/main/cpp/moonlight-common-c` no longer combines those flags and the released client has shipped.
- Moonlight Qt commit [`8369d1a`](https://github.com/moonlight-stream/moonlight-qt/commit/8369d1a0e11b999d4d1598f62ca5f6dea49602fb).
- Waypipe commit [`6cccb84b`](https://gitlab.freedesktop.org/mstoeckl/waypipe/-/commit/6cccb84b74f2e9e5e88a77d004a58c7a87f5b97e) with a 128M vsock socket buffer patch (`patches/waypipe-vsock-buffer-128m.patch`).
- mimalloc `3.7.2` ([microsoft/mimalloc](https://github.com/microsoft/mimalloc/releases/tag/v3.7.2)) in three `MI_SECURE` builds — `OFF` (`mimalloc`), `ON` (`mimalloc-secure`) and `FULL` (`mimalloc-secure-full`) — newer than the `3.3.2` shipped by nixpkgs.
- Patched Mesa `26.3.2` from the pinned nixpkgs with `patches/mesa-headless-virtio-modifiers.patch` appended (AMD virtio-gpu DMA-BUF modifier fix for radeonsi).

Downstream NixOS systems install the release packages without compiling them locally.

## Package outputs

- `packages.x86_64-linux.default`
- `packages.x86_64-linux.niri`
- `packages.x86_64-linux.niri-headless-bin`
- `packages.x86_64-linux.releaseBuild`
- `packages.x86_64-linux.elyterminal-bin`
- `packages.x86_64-linux.sunshine`
- `packages.x86_64-linux.sunshine-bin`
- `packages.x86_64-linux.sunshine-bin-cuda`
- `packages.x86_64-linux.sunshineReleaseBuild`
- `packages.x86_64-linux.sunshineReleaseBuildCuda`
- `packages.x86_64-linux.moonlight-qt`
- `packages.x86_64-linux.moonlight-qt-bin`
- `packages.x86_64-linux.moonlightReleaseBuild`
- `packages.x86_64-linux.waypipe`
- `packages.x86_64-linux.waypipe-bin`
- `packages.x86_64-linux.waypipeReleaseBuild`
- `packages.x86_64-linux.mimalloc`
- `packages.x86_64-linux.mimalloc-bin`
- `packages.x86_64-linux.mimallocReleaseBuild`
- `packages.x86_64-linux.mimalloc-secure`
- `packages.x86_64-linux.mimalloc-secure-bin`
- `packages.x86_64-linux.mimalloc-secureReleaseBuild`
- `packages.x86_64-linux.mimalloc-secure-full`
- `packages.x86_64-linux.mimalloc-secure-full-bin`
- `packages.x86_64-linux.mimalloc-secure-fullReleaseBuild`
- `packages.x86_64-linux.mesa`
- `packages.x86_64-linux.mesa-headless-bin`
- `packages.x86_64-linux.mesaReleaseBuild`

The default package remains Niri. `sunshine` and `sunshine-bin` are the standard Sunshine package; CUDA is only enabled by selecting `sunshine-bin-cuda` explicitly. `mesa` and `mesa-headless-bin` are the patched prebuilt Mesa; `mesaReleaseBuild` is the pinned source build used by release CI. The initial Mesa prebuilt supports `x86_64-linux` only, and the nixpkgs Mesa auxiliary outputs (`opencl`, `spirv2dxil`, `cross_tools`, `debug`) remain supplied by nixpkgs via passthru.

## Downstream NixOS usage

Import the provided module when NixOS configuration or another module should use the prebuilt `pkgs.niri`, `pkgs.sunshine`, `pkgs.moonlight-qt`, `pkgs.waypipe`, and `pkgs.mimalloc` packages:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    headless.url = "github:zeroqn/headless";
  };

  outputs = { nixpkgs, headless, ... }: {
    nixosConfigurations.host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        headless.nixosModules.default
        ({ pkgs, ... }: {
          programs.niri.enable = true;
          programs.niri.package = pkgs.niri;

          services.sunshine = {
            enable = true;
            package = pkgs.sunshine;
          };

          environment.systemPackages = [
            pkgs.elyterminal-headless-bin
            pkgs.moonlight-qt
            pkgs.waypipe
            pkgs.mimalloc
          ];

          hardware.graphics.enable = true;
        })
      ];
    };
  };
}
```

The overlay does not replace any nixpkgs package with ELYTerminal; it is exposed as `pkgs.elyterminal-headless-bin`. The overlay replaces nixpkgs `pkgs.waypipe` with the prebuilt package and also exposes the same package as `pkgs.waypipe-bin`. The overlay replaces nixpkgs `pkgs.mimalloc` with the prebuilt `MI_SECURE=OFF` package and exposes the same package as `pkgs.mimalloc-bin`, so a downstream allocator override such as `nixpkgs.config.packageOverrides` or an `LD_PRELOAD=libmimalloc.so` wrapper resolves to mimalloc 3.7.2 instead of the 3.3.2 in nixpkgs. The `MI_SECURE=ON` and `MI_SECURE=FULL` builds are exposed as `pkgs.mimalloc-secure`/`pkgs.mimalloc-secure-bin` and `pkgs.mimalloc-secure-full`/`pkgs.mimalloc-secure-full-bin`; both install `libmimalloc-secure.so` and add a `libmimalloc.so` symlink to it. The overlay replaces nixpkgs `pkgs.mesa` with the patched prebuilt package and exposes the same package as `pkgs.mesa-headless-bin`, so `hardware.graphics.package` (which defaults to `pkgs.mesa`) resolves to the patched Mesa on AMD virtio-gpu native-context guests. Packages that build against `pkgs.mesa`'s non-`out` outputs should use `pkgs.mesa-headless-release-build` instead.

For a CUDA-enabled Sunshine service, allow unfree packages in the downstream Nixpkgs configuration and select the CUDA package explicitly:

```nix
{
  nixpkgs.config.allowUnfree = true;
  services.sunshine.package = pkgs.sunshine-bin-cuda;
}
```

For DRM/KMS capture that requires Sunshine's privileged wrapper:

```nix
services.sunshine = {
  enable = true;
  capSysAdmin = true;
};
```

The Headless module preserves `cap_sys_admin,cap_sys_nice+p` for that opt-in wrapper.

Without the overlay or module:

```nix
environment.systemPackages = [
  headless.packages.${pkgs.system}.default
  headless.packages.${pkgs.system}.elyterminal-bin
  headless.packages.${pkgs.system}.sunshine-bin
  headless.packages.${pkgs.system}.moonlight-qt
  headless.packages.${pkgs.system}.waypipe
  headless.packages.${pkgs.system}.mimalloc
];

hardware.graphics.package = headless.packages.${pkgs.system}.mesa;
```

## Migrating from the standalone Sunshine flake

Replace:

```nix
sunshine-prebuilt.url = "github:zeroqn/sunshine";
```

with:

```nix
headless.url = "github:zeroqn/headless";
```

Then replace standalone package references with:

```nix
headless.packages.${pkgs.system}.sunshine-bin
headless.packages.${pkgs.system}.sunshine-bin-cuda
```

The standalone Sunshine repository is not modified by this repository change. Retiring or archiving it is a separate operation after the Headless release publishes and verifies both Sunshine variants.

## Migrating from the standalone Moonlight Qt flake

Replace:

```nix
moonlight-qt.url = "github:zeroqn/moonlight-qt";
```

with the shared Headless input:

```nix
headless.url = "github:zeroqn/headless";
```

Replace `moonlight-qt.nixosModules.default` with `headless.nixosModules.default`.

Existing overlay-based package references remain `pkgs.moonlight-qt`. Without the overlay, use:

```nix
headless.packages.${pkgs.system}.moonlight-qt
```

Source-build consumers replace the standalone `releaseBuild` output with:

```nix
headless.packages.${pkgs.system}.moonlightReleaseBuild
```

The standalone Moonlight Qt repository is not modified by this repository change. Retiring or archiving it is a separate operation after the Headless Moonlight release asset is published and verified.

## Release workflow

`.github/workflows/build-release.yml` runs on pushes to `main` and:

1. Builds Niri in its own package group.
2. Builds standard and CUDA Sunshine in a separate package group.
3. Builds Moonlight Qt in an independent package group.
4. Builds Waypipe in an independent package group.
5. Builds the `OFF`, `ON`, and `FULL` `MI_SECURE` mimalloc variants in one independent package group.
6. Builds patched Mesa in an independent package group.
7. Packages, checksums, and attests each successful group.
8. Serializes release publication without deleting the rolling `main-build` release.
9. Overwrites only assets owned by successful groups, leaving failed groups' existing assets intact.
10. Updates only the published groups in `release-assets.json`.
11. Commits the metadata and pushes it with a fetch-and-rebase retry (`push-release-metadata.sh`), so concurrent workflow runs (e.g. the weekly Mesa schedule) integrate instead of failing on a stale `main`.

After publishing assets manually, update all package metadata with:

```console
nix run .#update-release-assets
```

Refresh only one publication group with:

```console
PUBLISH_GROUPS=sunshine nix run .#update-release-assets
PUBLISH_GROUPS=niri nix run .#update-release-assets
PUBLISH_GROUPS=moonlight nix run .#update-release-assets
PUBLISH_GROUPS=waypipe nix run .#update-release-assets
PUBLISH_GROUPS=mimalloc nix run .#update-release-assets
PUBLISH_GROUPS=mesa nix run .#update-release-assets
```

## Live test

`test-sunshine-live.sh` builds `.#sunshineReleaseBuild`, starts it against a headless
wlroots compositor, and drives the moonlight-common-c test client through three
scenarios: one client with microphone audio captured from the `sunshine-mic` PipeWire
source, two clients with distinct paired certificates streaming at the same time, and a
reconnect with the same certificate. It exits non-zero if any check fails.

```console
just sunshine-live-test     # or: ./test-sunshine-live.sh
```

The run needs the paired client certificates, client state and `mic_client_res` from the
mic-diag harness (`TEST_ASSETS`, default `.scratch/mic-diag`); an existing Wayland socket
is reused, and logs land in `.scratch/sunshine-live/<timestamp>/`. Set `SUN_BIN` to test
a binary that is already built.
