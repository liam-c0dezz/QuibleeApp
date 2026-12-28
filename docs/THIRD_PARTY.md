# Third-party material

Two things in the app were made by others: the icons and the illustrations. Both come under the
MIT licence, which allows commercial use and asks that the copyright notice and the licence text
ship with the app. They do: both are shown in full in the app under Settings > Acknowledgements
(`Quiblee/Features/Settings/AcknowledgementsView.swift`).

| Library | Used for | Where it is stored | Licence |
|---|---|---|---|
| Heroicons, 24px solid (github.com/tailwindlabs/heroicons) | Every icon in the app: arrows, chevrons, check, close, plus, minus, bell, share, settings, lock, play and the rest | Path data in `Quiblee/DesignSystem/Tokens/QIconPaths.swift`. Source SVG files are in `scripts/icons/svg/`; `scripts/icons/generate.py` builds the Swift path data from them | MIT, Copyright (c) Tailwind Labs, Inc. |
| Fluent Emoji, 3D style (github.com/microsoft/fluentui-emoji) | The illustrations (`QArt`): reels, send, umbrella, hourglass, compass, clock, link, sun behind cloud, rainbow | PNG images in `Quiblee/DesignSystem/Art/Art.xcassets` | MIT, Copyright (c) Microsoft Corporation |

The cloud pictures (Quib's poses and the plain cloud, in
`Quiblee/DesignSystem/Mascot/Mascot.xcassets`) and the app icon are the project's own images, not
part of either library. Nothing is drawn in code as an illustration. There are no third-party
Swift packages and no third-party fonts.

If an illustration is added to `QArt`, it must come from a set whose licence is listed here, and
this file and the Acknowledgements screen must both be updated.

## Heroicons

```
MIT License

Copyright (c) Tailwind Labs, Inc.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Fluent Emoji

```
MIT License

Copyright (c) Microsoft Corporation.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
