# OSCAR Linux Builders

Build [OSCAR](https://gitlab.com/CrimsonNape/oscar-sql) as either a self-contained AppImage or a native Fedora RPM.

## Build scripts

| Script | Output | Build environment |
|---|---|---|
| `build-oscar-appimage.sh` | `OSCAR-x86_64.AppImage` | Ubuntu 22.04 container with a bundled Qt SDK |
| `build-oscar-rpm.sh` | `oscar-cpap-<version>-1.fc45.x86_64.rpm` | Fedora 45 container with Fedora's native Qt packages |

Both scripts automatically select the latest stable OSCAR GitLab tag. They build for **x86_64** and keep their source checkouts and build workspaces between runs.

## Prerequisites

- A Linux x86_64 system.
- **Podman** or **Docker** installed and able to run containers. Rootless Podman is supported.
- Internet access to retrieve the container image, OSCAR source, and build dependencies.
- Sufficient free disk space for the container image, Qt/build dependencies, and build workspace.

No Qt development packages or compiler toolchain are required on the host; the scripts install build dependencies inside their containers.

## Usage

Clone this repository and make the scripts executable:

```bash
git clone https://github.com/USERNAME/REPOSITORY.git
cd REPOSITORY
chmod +x build-oscar-appimage.sh build-oscar-rpm.sh
```

Build an AppImage:

```bash
./build-oscar-appimage.sh
```

Build a Fedora RPM:

```bash
./build-oscar-rpm.sh
```

By default, the scripts create these directories under `~/src/oscar-build/`:

```text
appimage/
rpm/
```

The generated files are placed in their respective directories:

- `~/src/oscar-build/appimage/OSCAR-x86_64.AppImage`
- `~/src/oscar-build/rpm/oscar-cpap-<version>-1.fc45.x86_64.rpm`

Install the RPM with:

```bash
sudo dnf install ~/src/oscar-build/rpm/oscar-cpap-*.rpm
```

## Options

By default, both scripts select the latest stable tag matching `MAJOR.MINOR.PATCH`. To build a specific branch or tag, set `REF`:

```bash
REF=v2.2.0 ./build-oscar-appimage.sh
REF=v2.2.0 ./build-oscar-rpm.sh
```

The AppImage builder also accepts `QT_VERSION` (default: `6.10.1`):

```bash
QT_VERSION=6.10.1 ./build-oscar-appimage.sh
```

To change the common workspace location, set `OSCAR_BUILD_ROOT`. The `appimage` and `rpm` subdirectories are created beneath it:

```bash
OSCAR_BUILD_ROOT="$HOME/Projects/oscar-build" ./build-oscar-appimage.sh
OSCAR_BUILD_ROOT="$HOME/Projects/oscar-build" ./build-oscar-rpm.sh
```

## Notes

- The AppImage builder uses Ubuntu 22.04 and downloads Qt with `aqtinstall`; it packages the application and its Qt dependencies using `linuxdeploy`.
- The RPM builder uses Fedora 45's native build toolchain and Qt packages. The resulting RPM is currently targeted at Fedora 45 x86_64.
- The RPM launcher sets `QT_QPA_PLATFORMTHEME=gtk3` so OSCAR's light/dark theme switching works in KDE.
- Containers are removed automatically after each build. The host-side workspaces and source checkouts remain for subsequent builds.
- These scripts package OSCAR from its upstream GitLab repository; they do not modify OSCAR's source repository or your personal OSCAR profiles/data.
