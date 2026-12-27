# OSCAR Linux Builders

Build [OSCAR](https://gitlab.com/CrimsonNape/oscar-sql) as an x86_64 AppImage or a native Fedora RPM.

## Build scripts

| Script | Result | Build environment |
|---|---|---|
| `build-oscar-appimage.sh` | `OSCAR-<version>-x86_64.AppImage` | Ubuntu 22.04 container with Qt 6.10.1 (default) |
| `build-oscar-rpm.sh` | `oscar-cpap-<version>-1.fc45.x86_64.rpm` | Fedora 45 container with Fedora's native Qt packages |

Both scripts automatically find the latest stable OSCAR version tag on GitLab. They build inside containers, so Qt development libraries and compiler toolchains do not need to be installed on the host.

## Prerequisites

- A Linux **x86_64** system.
- Git, Bash, and either **Podman** (recommended) or **Docker**.
- Internet access and enough free disk space for the container image, build dependencies, and source tree.

Install Git, Bash, and Podman using the package manager:

```bash
# Fedora, RHEL, CentOS Stream, Rocky Linux, and AlmaLinux
sudo dnf install -y git bash podman
```

For Docker, install Docker Engine using your distribution's instructions and ensure your user can access the Docker daemon. The scripts automatically use Podman when available, otherwise Docker.

Check that your container engine is ready:

```bash
podman info
# Or, if using Docker:
docker info
```

## Usage

Clone the repository and enter its directory:

```bash
git clone https://github.com/Zoxjib/OSCAR-Linux-Builders.git
cd OSCAR-Linux-Builders
chmod +x build-oscar-appimage.sh build-oscar-rpm.sh
```

Build the AppImage:

```bash
./build-oscar-appimage.sh
```

Build the Fedora RPM:

```bash
./build-oscar-rpm.sh
```

## Output

By default, persistent workspaces and build outputs are stored under `~/src/oscar-build/`:

```text
~/src/oscar-build/
├── appimage/
│   └── OSCAR-<version>-x86_64.AppImage
└── rpm/
    └── oscar-cpap-<version>-1.fc45.x86_64.rpm
```

Install the RPM on Fedora 45 with:

```bash
sudo dnf install ~/src/oscar-build/rpm/oscar-cpap-*.rpm
```

The AppImage filename includes the OSCAR version. To launch it, use the exact filename created by the build. For example, if the build produced `OSCAR-2.2.0-x86_64.AppImage`:

```bash
cd ~/src/oscar-build/appimage
chmod +x OSCAR-2.2.0-x86_64.AppImage
./OSCAR-2.2.0-x86_64.AppImage
```

Replace `2.2.0` with the version shown in your actual filename. AppImages can also be launched directly from a file manager after making them executable.

## Options

By default, each script selects the latest stable tag in `MAJOR.MINOR.PATCH` format. To build a specific tag or branch, set `REF`:

```bash
REF=v2.2.0 ./build-oscar-appimage.sh
REF=v2.2.0 ./build-oscar-rpm.sh
```

The AppImage builder also accepts `QT_VERSION` (default: `6.10.1`):

```bash
QT_VERSION=6.10.1 ./build-oscar-appimage.sh
```

To change the common workspace location, set `OSCAR_BUILD_ROOT`. Each script creates its own `appimage` or `rpm` subdirectory beneath it:

```bash
OSCAR_BUILD_ROOT="$HOME/Projects/oscar-build" ./build-oscar-appimage.sh
OSCAR_BUILD_ROOT="$HOME/Projects/oscar-build" ./build-oscar-rpm.sh
```

## Notes

- The **AppImage** is built in Ubuntu 22.04 using Qt and `linuxdeploy`; it is intended to run on compatible x86_64 Linux distributions.
- The **RPM** is built against Fedora 45's native Qt packages and currently targets **Fedora 45 x86_64**. Do not assume it is compatible with other Fedora releases or RPM-based distributions without testing.
- The RPM launcher sets `QT_QPA_PLATFORMTHEME=gtk3` so OSCAR's light/dark theme switching works under KDE.
- Containers are removed automatically after each build. Host-side workspaces and source checkouts are retained for subsequent builds.
- The scripts build from the upstream OSCAR GitLab repository. They do not modify the upstream project or your personal OSCAR profiles and data.
