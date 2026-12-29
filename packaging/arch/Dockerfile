# The Arch containers of the package (SL-057). `containers`, beside this file,
# builds and runs them.

# What the package depends on, read from its PKGBUILD, and an ordinary user.
FROM archlinux:latest AS depends
ENV LANG=C.UTF-8
COPY PKGBUILD /tmp/PKGBUILD
RUN bash -c '. /tmp/PKGBUILD && pacman -Syu --noconfirm --needed "${depends[@]}"' && \
  useradd --create-home user

# Runs makepkg and namcap.
FROM depends AS build
RUN pacman -S --noconfirm --needed base-devel sbcl namcap
COPY inside /usr/local/bin/inside

# Probes the installed package: no SBCL, only what the probes need, SLY's source
# among it. foot needs a font.
FROM depends AS clean
RUN pacman -S --noconfirm --needed bubblewrap binutils coreutils ttf-dejavu
COPY sly /opt/sly
COPY inside /usr/local/bin/inside

# Runs the suites of an unpacked release: what only the tests need goes on top of
# the build's SBCL. lisp/ is FiveAM and its libraries, which Arch does not have.
FROM build AS suites
RUN pacman -S --noconfirm --needed wtype fd wayland-protocols wlr-protocols ttf-dejavu && \
  printf '#!/bin/sh\nPATH=/usr/bin; export PATH; exec "$@"\n' >/usr/local/bin/orrery-run && \
  chmod 755 /usr/local/bin/orrery-run
COPY lisp /opt/lisp
