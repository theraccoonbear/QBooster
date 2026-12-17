# Third-party notices

Software from other projects that builds made by this repository contain.

## SDL2

The desktop downloads of SSS (macOS, Linux and Steam Deck; docs/adr/1462-desktop-builds-of-sss.md) link SDL 2.32.10 statically, built unchanged from its release source (`SDL2-2.32.10.tar.gz`, SHA-256 `5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165`). The iOS build links the same release statically, and the Android build carries it as `libSDL2.so` inside the APK. SDL2 is under the zlib licence, which permits static linking and redistribution in binary form; its notice must stay with source distributions, and an acknowledgment in a product's documentation is appreciated but not required. The licence, from the release's `LICENSE.txt`:

```
Copyright (C) 1997-2025 Sam Lantinga <slouken@libsdl.org>

This software is provided 'as-is', without any express or implied
warranty.  In no event will the authors be held liable for any damages
arising from the use of this software.

Permission is granted to anyone to use this software for any purpose,
including commercial applications, and to alter it and redistribute it
freely, subject to the following restrictions:

1. The origin of this software must not be misrepresented; you must not
   claim that you wrote the original software. If you use this software
   in a product, an acknowledgment in the product documentation would be
   appreciated but is not required.
2. Altered source versions must be plainly marked as such, and must not be
   misrepresented as being the original software.
3. This notice may not be removed or altered from any source distribution.
```
