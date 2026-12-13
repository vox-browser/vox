Name: vox
Version: @VERSION@
Release: 1
Summary: Vox web browser
License: GPL-2.0-or-later
URL: https://vox-browser.org
%global debug_package %{nil}
%global __os_install_post %{nil}

%description
A web browser written in V with its own rendering engine.

%install
mkdir -p "%{buildroot}"
cp -a "%{_sourcedir}/usr" "%{buildroot}/"

%files
/usr/bin/vox
/usr/lib/vox
/usr/share/applications/vox.desktop
/usr/share/icons/hicolor/1024x1024/apps/vox.png
/usr/share/doc/vox
