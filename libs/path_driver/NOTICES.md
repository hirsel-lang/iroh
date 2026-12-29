# Third-Party Notices

This package (`hirsel.ai/path_driver`) is licensed under the MIT license and
adapts path selection logic from the following third-party software.

## iroh (`n0-computer/iroh`, `biased_rtt_path_selector.rs`)

- **Upstream:** https://github.com/n0-computer/iroh/blob/0d25f5fe0a96610c57eec01111424a20b246fd9c/iroh/src/socket/biased_rtt_path_selector.rs (`0d25f5fe0a96610c57eec01111424a20b246fd9c`)
- **Files:** `libs/path_driver/*.hirsel`
- **Changes:** Ported and adapted the biased RTT path selection rule to Hirsel, used under the MIT option of upstream's dual MIT/Apache-2.0 license.
- **License:** MIT

```text
Copyright 2025 N0, INC.

Permission is hereby granted, free of charge, to any
person obtaining a copy of this software and associated
documentation files (the "Software"), to deal in the
Software without restriction, including without
limitation the rights to use, copy, modify, merge,
publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software
is furnished to do so, subject to the following
conditions:

The above copyright notice and this permission notice
shall be included in all copies or substantial portions
of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF
ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED
TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT
SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION
OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR
IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER
DEALINGS IN THE SOFTWARE.
```
