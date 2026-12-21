# Third-party notices

The Hirsel source in this package is covered by the [MIT license](LICENSE).

The frame snapshots in `laws.hirsel` repeat byte strings published in the tests of
n0-computer/iroh (`iroh-relay/src/protos/relay.rs` at 395220b7), which is available under
the MIT or Apache-2.0 license:

> Copyright 2025 N0, INC.
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this
> software and associated documentation files (the "Software"), to deal in the Software
> without restriction, including without limitation the rights to use, copy, modify,
> merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
> permit persons to whom the Software is furnished to do so, subject to the following
> conditions:
>
> The above copyright notice and this permission notice shall be included in all copies
> or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED,
> INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A
> PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT
> HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF
> CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE
> OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

The edwards25519 constants follow RFC 8032, whose code components are available under the
Revised BSD License described in the
[IETF Trust Legal Provisions](https://trustee.ietf.org/documents/trust-legal-provisions/).

Relay Ping (type 9) at each RFC 9000 §16 variable-length integer width, with a network-order value and every proper prefix. Protocol facts only.
