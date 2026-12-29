# The two Arch containers of the package (SL-057). `containers`, beside this file,
# builds and runs them.

# What the package depends on, read from its PKGBUILD, and an ordinary user.
FROM archlinux:latest AS depends
ENV LANG=C.UTF-8
COPY PKGBUILD /tmp/PKGBUILD
RUN bash -c '. /tmp/PKGBUILD && pacman -Syu --noconfirm --needed "${depends[@]}"' && \
  useradd --create-home user

# Runs makepkg and namcap. The suites' stage (PHASE-11) goes on top of this one.
FROM depends AS build
RUN pacman -S --noconfirm --needed base-devel sbcl namcap
COPY inside /usr/local/bin/inside

# Probes the installed package: no SBCL, only what the probes need, SLY's source
# among it. foot needs a font.
FROM depends AS clean
RUN pacman -S --noconfirm --needed bubblewrap binutils coreutils ttf-dejavu
COPY sly /opt/sly
COPY inside /usr/local/bin/inside
