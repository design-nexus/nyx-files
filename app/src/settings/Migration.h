// SPDX-License-Identifier: MIT
#pragma once

#include <QString>

/// Files was asc-files for a while (`$XDG_CONFIG_HOME/asc-files`, `$XDG_STATE_HOME/asc-files`).
/// The first time Files runs as nyx-files, it takes a copy of what was kept there: the settings
/// file (`asc-files.ini` becomes `nyx-files.ini`), folder views, customizations, favorites,
/// actions and visits. Nothing already in the nyx-files folders is replaced (legacy Files keeps
/// its favorites and actions there too), and the old folders are left as they were. A key in
/// the settings file records that it ran, so it runs once.
namespace Migration {

/// Copies from the asc-files folders under `configHome` and `stateHome`, once.
void fromAsc(const QString &configHome, const QString &stateHome);

/// `fromAsc` for the user's own folders.
void run();

} // namespace Migration
