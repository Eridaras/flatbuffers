# Native Linux x86-64 validation

The workflow checks out the exact PR 9638 head at 7d7bd818f303607beba5e9b4d790c762ae173794. GCC 13 and Clang 18 build in strict Release mode with Makefiles and with Ninja plus inherited Fortify 2 and disabled libstdc++ assertions. It checks effective settings for each flatc unit and verifies the executable and 95 generated outputs after packaging. The inherited jobs exercise the source guard with incompatible settings.
