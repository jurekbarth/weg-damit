#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
swiftc -module-cache-path "$XDG_CACHE_HOME/wegdamit" Sources/Core.swift Sources/Providers.swift Sources/Market.swift Sources/CLI.swift Sources/Store.swift Tests/Check.swift -o build/check
build/check "$@"
