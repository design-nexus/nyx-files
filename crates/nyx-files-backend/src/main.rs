// SPDX-License-Identifier: MIT
//! The Files backend process: serves the protocol on stdin and stdout.

fn main() {
    nyx_files_backend::serve(std::io::stdin().lock(), std::io::stdout());
}
